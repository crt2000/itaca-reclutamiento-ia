import 'package:root_crew_org_chart/features/org_chart/data/org_repository.dart';
import 'package:root_crew_org_chart/features/org_chart/domain/org_models.dart';

import '../../../core/network/api_exception.dart';
import '../../org_chart/domain/entities/area.dart';
import '../../org_chart/domain/repositories/org_chart_repository.dart';
import 'organigrama_api.dart';
import 'organigrama_desde_puestos.dart';

typedef _Foto = Map<String, ({String nombre, String? padreId, TipoNodo tipo})>;

/// Organigrama contra el backend real (S6-A4).
///
///  - El árbol sale de las áreas y puestos de la API (`a<id>` / `p<id>`).
///  - El estado (borrador/validado), quién y cuándo salen de
///    `GET /org/organigrama/estado` por unidad de negocio.
///  - Validar usa `POST /org/organigrama/validar` con la revisión consultada:
///    si cambió, la API responde 409 y el controlador recarga y avisa.
///  - Los cambios del constructor se guardan con las rutas de áreas y puestos.
///    Los nodos nuevos llegan con id temporal (`n…`); tras guardar, el
///    controlador vuelve a consultar y quedan con su id real.
///
/// Un Gerente de Unidad valida solo su unidad. Para los demás roles el estado
/// es "validado" únicamente si todas las unidades lo están.
class OrganigramaRemoto implements OrgRepository, OrgRepoRemoto {
  OrganigramaRemoto(
    this._puestos,
    this._api, {
    required this.nombreEmpresa,
    required this.usuarioId,
    required this.usuarioNombre,
    this.unidadId,
  });

  final OrgChartRepository _puestos;
  final OrganigramaApi _api;
  final String nombreEmpresa;
  final String usuarioId;
  final String usuarioNombre;

  /// Unidad asignada al usuario (la que valida un Gerente de Unidad).
  final int? unidadId;

  final Map<int, int> _revisiones = {};
  final Map<int, int> _areaDePuesto = {};
  _Foto _foto = {};

  @override
  Future<Organigrama> cargar() => _traducir(() async {
        final areas = await _puestos.listarAreas();
        final puestos = await _puestos.listarTodosLosPuestos();
        final nodos = OrganigramaDesdePuestos.construirNodos(
          areas,
          puestos,
          empresa: nombreEmpresa,
        );
        _foto = _fotografiar(nodos);
        _areaDePuesto
          ..clear()
          ..addEntries(puestos.map((p) => MapEntry(p.id, p.areaId)));

        final unidades = unidadId != null
            ? [unidadId!]
            : [
                for (final a in areas)
                  if (a.esRaiz && a.tipo == TipoArea.unidadNegocio) a.id,
              ];
        final estados = [for (final u in unidades) await _api.estado(u)];
        for (final e in estados) {
          _revisiones[e.unidadId] = e.revision;
        }
        final validado = estados.isNotEmpty && estados.every((e) => e.validado);
        EstadoUnidad? ultimo;
        if (validado) {
          for (final e in estados) {
            if (ultimo == null ||
                (e.validadoEn != null &&
                    (ultimo.validadoEn == null || e.validadoEn!.isAfter(ultimo.validadoEn!)))) {
              ultimo = e;
            }
          }
        }
        return Organigrama(
          nodos: nodos,
          estado: validado ? EstadoOrganigrama.validado : EstadoOrganigrama.borrador,
          validadoPor: validado ? _nombreDe(ultimo?.validadoPor) : null,
          validadoEn: validado ? ultimo?.validadoEn : null,
        );
      });

  String _nombreDe(String? id) =>
      id == null || id == usuarioId ? usuarioNombre : 'Gerente de la unidad';

  @override
  Future<({String por, DateTime en})> validar(String usuario) => _traducir(() async {
        final unidad = unidadId;
        if (unidad == null) {
          throw const OrgRepoException(
              'Tu usuario no tiene una unidad asignada para validar el organigrama.');
        }
        final r = await _api.validar(unidad, _revisiones[unidad] ?? 1);
        return (por: usuario, en: r.validadoEn ?? DateTime.now());
      });

  @override
  Future<void> guardarNodos(List<OrgNodo> nodos) => _traducir(() async {
        final ahora = {for (final n in nodos) n.id: n};
        final previos = _foto;
        final reales = <String, ({TipoNodo tipo, int id})>{
          for (final e in previos.entries)
            if (_esReal(e.key)) e.key: (tipo: e.value.tipo, id: int.parse(e.key.substring(1))),
        };

        // 1. Altas (el padre siempre se crea antes que sus hijos).
        var pendientes = [
          for (final n in nodos)
            if (!previos.containsKey(n.id) && n.id != OrganigramaDesdePuestos.idEmpresa) n,
        ];
        while (pendientes.isNotEmpty) {
          final siguiente = <OrgNodo>[];
          for (final n in pendientes) {
            final padre = n.padreId;
            if (padre != null &&
                padre != OrganigramaDesdePuestos.idEmpresa &&
                !reales.containsKey(padre)) {
              siguiente.add(n); // su padre aún no existe en la API
              continue;
            }
            final id = await _crear(n, padre == null ? null : reales[padre]);
            reales[n.id] = (tipo: n.tipo, id: id);
          }
          if (siguiente.length == pendientes.length) {
            throw const OrgRepoException('No se pudo ubicar el padre del nodo nuevo.');
          }
          pendientes = siguiente;
        }

        // 2. Cambios de nombre o de padre.
        for (final e in ahora.entries) {
          final previo = previos[e.key];
          final r = reales[e.key];
          if (previo == null || r == null) continue;
          final n = e.value;
          final cambios = <String, Object?>{};
          if (previo.nombre != n.nombre) cambios['nombre'] = n.nombre;
          if (previo.padreId != n.padreId) {
            cambios.addAll(_cambiosDePadre(n, r.id, reales));
          }
          if (cambios.isEmpty) continue;
          if (n.tipo == TipoNodo.area) {
            await _api.actualizarArea(r.id, cambios);
          } else {
            await _api.actualizarPuesto(r.id, cambios);
            if (cambios['area_id'] is int) _areaDePuesto[r.id] = cambios['area_id']! as int;
          }
        }

        // 3. Bajas: primero las hojas, luego sus padres.
        final bajas = [
          for (final k in previos.keys)
            if (!ahora.containsKey(k) && reales.containsKey(k)) k,
        ]..sort((a, b) => _profundidad(b, previos).compareTo(_profundidad(a, previos)));
        for (final k in bajas) {
          final r = reales[k]!;
          if (r.tipo == TipoNodo.area) {
            await _api.eliminarArea(r.id);
          } else {
            await _api.eliminarPuesto(r.id);
          }
        }
      });

  Future<int> _crear(OrgNodo n, ({TipoNodo tipo, int id})? padre) {
    final nombre = n.nombre;
    if (n.tipo == TipoNodo.area) {
      if (padre == null) {
        return _api.crearArea(nombre: nombre, tipo: 'unidad_negocio');
      }
      if (padre.tipo != TipoNodo.area) {
        throw const OrgRepoException(
            'Un área solo puede depender de otra área o de la empresa.');
      }
      return _api.crearArea(nombre: nombre, tipo: 'area', padreId: padre.id);
    }
    if (padre == null) {
      throw const OrgRepoException('Un puesto debe estar dentro de un área.');
    }
    if (padre.tipo == TipoNodo.area) {
      return _api.crearPuesto(nombre: nombre, areaId: padre.id);
    }
    final area = _areaDePuesto[padre.id];
    if (area == null) throw const OrgRepoException('No se encontró el área del jefe.');
    return _api.crearPuesto(nombre: nombre, areaId: area, reportaAId: padre.id);
  }

  Map<String, Object?> _cambiosDePadre(
    OrgNodo n,
    int id,
    Map<String, ({TipoNodo tipo, int id})> reales,
  ) {
    final padre = n.padreId == null ? null : reales[n.padreId!];
    final sinPadre = n.padreId == null || n.padreId == OrganigramaDesdePuestos.idEmpresa;
    if (n.tipo == TipoNodo.area) {
      if (sinPadre) return {'area_padre_id': null, 'tipo': 'unidad_negocio'};
      if (padre == null || padre.tipo != TipoNodo.area) {
        throw const OrgRepoException(
            'Un área solo puede depender de otra área o de la empresa.');
      }
      return {'area_padre_id': padre.id};
    }
    if (padre == null) throw const OrgRepoException('Un puesto debe estar dentro de un área.');
    if (padre.tipo == TipoNodo.area) {
      return {'area_id': padre.id, 'reporta_a_puesto_id': null};
    }
    final area = _areaDePuesto[padre.id];
    return {'reporta_a_puesto_id': padre.id, if (area != null) 'area_id': area};
  }

  static bool _esReal(String id) =>
      id.length > 1 &&
      (id.startsWith('a') || id.startsWith('p')) &&
      int.tryParse(id.substring(1)) != null;

  static int _profundidad(String id, _Foto foto) {
    var d = 0;
    var actual = foto[id]?.padreId;
    while (actual != null && d < 1000) {
      d++;
      actual = foto[actual]?.padreId;
    }
    return d;
  }

  static _Foto _fotografiar(List<OrgNodo> nodos) =>
      {for (final n in nodos) n.id: (nombre: n.nombre, padreId: n.padreId, tipo: n.tipo)};

  /// ApiException → excepciones que entiende el controlador (409 = conflicto).
  Future<T> _traducir<T>(Future<T> Function() accion) async {
    try {
      return await accion();
    } on ApiException catch (e) {
      throw e.codigo == 409
          ? OrgConflictoException(e.mensaje)
          : OrgRepoException(e.mensaje);
    }
  }
}
