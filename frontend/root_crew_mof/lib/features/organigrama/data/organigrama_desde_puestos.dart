import 'package:root_crew_org_chart/features/org_chart/data/org_repository.dart';
import 'package:root_crew_org_chart/features/org_chart/domain/org_models.dart';

import '../../org_chart/domain/entities/area.dart';
import '../../org_chart/domain/entities/puesto.dart';
import '../../org_chart/domain/repositories/org_chart_repository.dart';

/// Un cambio del organigrama para la auditoría (mismo formato del contrato:
/// `accion`, `entidad`, `campo`, `valor_anterior`, `valor_nuevo`).
typedef CambioOrganigrama = ({
  String accion,
  String entidad,
  String entidadId,
  String entidadNombre,
  String? campo,
  String? valorAnterior,
  String? valorNuevo,
});

/// Conecta el organigrama de Edu (`root_crew_org_chart`) con los datos reales:
///  - Arma el árbol con las áreas y puestos de la empresa (repositorio de
///    Dayana, que lee la API de Dandy o los datos de ejemplo).
///    Área → subáreas · Área → puestos sin jefe · Puesto → puestos que le reportan.
///  - Conserva el borrador y la validación mientras la app esté abierta
///    (se ve el mismo estado al volver a entrar con otro usuario de la empresa),
///    salvo que los puestos hayan cambiado: entonces se arma de nuevo.
///  - Avisa cada cambio con [alCambiar] (la auditoría de ejemplo lo registra).
///
/// Pendiente del backend: guardar los cambios del constructor y el endpoint de
/// validación (Diego). Hoy esos dos viven solo en la app.
typedef _Foto = Map<String, ({String nombre, String? padreId, TipoNodo tipo})>;

/// Estado del organigrama de una empresa. Vive mientras la app esté abierta
/// y lo comparten las sesiones de esa empresa.
class MemoriaOrganigrama {
  Organigrama? _org;
  String? _huellaBase;
  _Foto _foto = {};
  bool _validado = false;
}

class OrganigramaDesdePuestos implements OrgRepository {
  OrganigramaDesdePuestos(
    this._puestos, {
    required this.nombreEmpresa,
    MemoriaOrganigrama? memoria,
    this.alCambiar,
  }) : _m = memoria ?? MemoriaOrganigrama();

  final OrgChartRepository _puestos;

  /// Nodo superior del árbol: una empresa puede tener varias unidades de
  /// negocio raíz y el árbol necesita una sola cima.
  final String nombreEmpresa;
  final MemoriaOrganigrama _m;
  final void Function(CambioOrganigrama cambio)? alCambiar;

  @override
  Future<Organigrama> cargar() async {
    final areas = await _puestos.listarAreas();
    final puestos = await _puestos.listarTodosLosPuestos();
    final base = construirNodos(areas, puestos, empresa: nombreEmpresa);
    final huella = _huella(base);
    if (_m._org == null || huella != _m._huellaBase) {
      _m
        .._org = Organigrama(nodos: base)
        .._huellaBase = huella
        .._foto = _fotografiar(base)
        .._validado = false;
    }
    return _m._org!;
  }

  @override
  Future<void> guardarNodos(List<OrgNodo> nodos) async {
    final org = _m._org;
    // El controlador ya devolvió el estado a borrador: si estaba validado,
    // ese cambio también queda en el historial.
    if (_m._validado) {
      _m._validado = false;
      _avisar('editar', 'organigrama', 'organigrama', 'Organigrama $nombreEmpresa',
          campo: 'estado', antes: 'validado', despues: 'borrador');
    }
    final ahora = _fotografiar(nodos);
    for (final e in ahora.entries) {
      final previo = _m._foto[e.key];
      final n = e.value;
      if (previo == null) {
        _avisar('crear', n.tipo.name, e.key, n.nombre, despues: n.nombre);
        continue;
      }
      if (previo.nombre != n.nombre) {
        _avisar('editar', n.tipo.name, e.key, n.nombre,
            campo: 'nombre', antes: previo.nombre, despues: n.nombre);
      }
      if (previo.padreId != n.padreId) {
        _avisar('editar', n.tipo.name, e.key, n.nombre,
            campo: n.tipo == TipoNodo.area ? 'area_padre' : 'reporta_a',
            antes: _nombreEn(_m._foto, previo.padreId),
            despues: _nombreEn(ahora, n.padreId));
      }
    }
    for (final e in _m._foto.entries) {
      if (!ahora.containsKey(e.key)) {
        _avisar('eliminar', e.value.tipo.name, e.key, e.value.nombre,
            antes: e.value.nombre);
      }
    }
    _m._foto = ahora;
    if (org != null && !identical(org.nodos, nodos)) {
      org.nodos
        ..clear()
        ..addAll(nodos);
    }
  }

  @override
  Future<({String por, DateTime en})> validar(String usuario) async {
    _m._validado = true;
    _avisar('validar', 'organigrama', 'organigrama', 'Organigrama $nombreEmpresa',
        campo: 'estado', antes: 'borrador', despues: 'validado');
    return (por: usuario, en: DateTime.now());
  }

  void _avisar(
    String accion,
    String entidad,
    String id,
    String nombre, {
    String? campo,
    String? antes,
    String? despues,
  }) =>
      alCambiar?.call((
        accion: accion,
        entidad: entidad,
        entidadId: id,
        entidadNombre: nombre,
        campo: campo,
        valorAnterior: antes,
        valorNuevo: despues,
      ));

  static String? _nombreEn(_Foto foto, String? id) =>
      id == null ? null : foto[id]?.nombre;

  static _Foto _fotografiar(List<OrgNodo> nodos) =>
      {for (final n in nodos) n.id: (nombre: n.nombre, padreId: n.padreId, tipo: n.tipo)};

  static String _huella(List<OrgNodo> nodos) =>
      nodos.map((n) => '${n.id}|${n.nombre}|${n.padreId}').join(';');

  static const idEmpresa = 'empresa';

  /// Áreas y puestos → nodos del árbol de Edu. Ids: `a<id>` y `p<id>`.
  /// Con [empresa], un nodo con su nombre encabeza las unidades raíz.
  /// Si un "reporta a" apunta a un puesto que no existe o formaría un ciclo,
  /// el puesto cuelga de su área (el árbol nunca se rompe).
  static List<OrgNodo> construirNodos(
    List<Area> areas,
    List<PuestoResumen> puestos, {
    String? empresa,
  }) {
    final cima = empresa == null ? null : idEmpresa;
    final idsArea = {for (final a in areas) a.id};
    final idsPuesto = {for (final p in puestos) p.id};
    final jefe = <int, int?>{
      for (final p in puestos)
        p.id: p.reportaAPuestoId != null && idsPuesto.contains(p.reportaAPuestoId)
            ? p.reportaAPuestoId
            : null,
    };
    bool formaCiclo(int id) {
      final vistos = <int>{id};
      var actual = jefe[id];
      while (actual != null) {
        if (!vistos.add(actual)) return true;
        actual = jefe[actual];
      }
      return false;
    }

    for (final p in puestos) {
      if (formaCiclo(p.id)) jefe[p.id] = null;
    }

    final ordenadas = ArbolAreas(areas).enOrdenDeArbol();
    return [
      if (empresa != null)
        OrgNodo(id: idEmpresa, tipo: TipoNodo.area, nombre: empresa, padreId: null),
      for (final a in ordenadas)
        OrgNodo(
          id: 'a${a.id}',
          tipo: TipoNodo.area,
          nombre: a.nombre,
          padreId: a.areaPadreId != null && idsArea.contains(a.areaPadreId)
              ? 'a${a.areaPadreId}'
              : cima,
        ),
      for (final p in puestos)
        OrgNodo(
          id: 'p${p.id}',
          tipo: TipoNodo.puesto,
          nombre: p.nombre,
          padreId: jefe[p.id] != null
              ? 'p${jefe[p.id]}'
              : idsArea.contains(p.areaId)
                  ? 'a${p.areaId}'
                  : cima,
        ),
    ];
  }
}

/// Rol de la sesión (login de Isabel) → rol que entiende la pantalla de Edu.
RolUsuario rolParaOrganigrama(String nombreRol) => RolUsuario.values.byName(nombreRol);
