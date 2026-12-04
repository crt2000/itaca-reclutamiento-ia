import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;

import '../../domain/errors/org_exception.dart';
import '../api/org_api_client.dart';

/// Imita el backend de Dandy en memoria, con los mismos endpoints, JSON y
/// códigos de error (404 / 409 / 422). Así las pantallas funcionan sin servidor
/// y, al cambiar USE_MOCK=false, no hay que tocar nada más.
///
/// Los cambios se pierden al cerrar la app (no hay base de datos).
class OrgMockApi implements OrgApiClient {
  OrgMockApi({
    Future<String> Function()? cargarSeed,
    this.latencia = const Duration(milliseconds: 250),
  }) : _cargarSeed = cargarSeed ??
            (() => rootBundle.loadString('assets/mock/org_mof_mock.json'));

  static const rutaSeed = 'assets/mock/org_mof_mock.json';

  final Future<String> Function() _cargarSeed;

  /// Retardo simulado para ver los indicadores de carga.
  final Duration latencia;

  final List<Map<String, dynamic>> _areas = [];
  final List<Map<String, dynamic>> _procesos = [];
  final List<Map<String, dynamic>> _puestos = [];
  int _sigArea = 1;
  int _sigProceso = 1;
  int _sigPuesto = 1;
  Future<void>? _carga;

  // ------------------------------------------------------------------ HTTP

  @override
  Future<dynamic> get(String ruta, {Map<String, dynamic>? query}) async {
    await _preparar();
    final q = query ?? const <String, dynamic>{};
    switch (_segmentos(ruta)) {
      case ['areas']:
        return _listarAreas(q);
      case ['areas', final id]:
        return _copia(_area(_id(id)));
      case ['procesos']:
        return _listarProcesos(q);
      case ['procesos', final id]:
        return _copia(_proceso(_id(id)));
      case ['puestos']:
        return _listarPuestos(q);
      case ['puestos', final id]:
        return _detalle(_puesto(_id(id)));
      case ['puestos', final id, 'mof']:
        final mof = _puesto(_id(id))['mof'];
        if (mof == null) {
          throw const OrgException('El puesto aún no tiene ficha MOF.', codigo: 404);
        }
        return _copia(mof);
      case ['puestos', final id, 'procesos']:
        return _procesosVinculados(_puesto(_id(id)));
    }
    throw OrgException('El mock no implementa GET $ruta', codigo: 404);
  }

  @override
  Future<dynamic> post(String ruta, {Object? body}) async {
    await _preparar();
    final b = _cuerpo(body);
    switch (_segmentos(ruta)) {
      case ['puestos']:
        return _crearPuesto(b);
      case ['areas']:
        return _crearArea(b);
      case ['procesos']:
        return _crearProceso(b);
    }
    throw OrgException('El mock no implementa POST $ruta', codigo: 404);
  }

  @override
  Future<dynamic> patch(String ruta, {Object? body}) async {
    await _preparar();
    switch (_segmentos(ruta)) {
      case ['puestos', final id]:
        return _actualizarPuesto(_id(id), _cuerpo(body));
    }
    throw OrgException('El mock no implementa PATCH $ruta', codigo: 404);
  }

  @override
  Future<dynamic> put(String ruta, {Object? body}) async {
    await _preparar();
    switch (_segmentos(ruta)) {
      case ['puestos', final id, 'mof']:
        final p = _puesto(_id(id));
        p['mof'] = _nuevaMof(_cuerpo(body), _versionMof(p));
        p['updated_at'] = _ahora();
        return _copia(p['mof']);
    }
    throw OrgException('El mock no implementa PUT $ruta', codigo: 404);
  }

  @override
  Future<void> delete(String ruta) async {
    await _preparar();
    switch (_segmentos(ruta)) {
      case ['puestos', final id]:
        final puestoId = _id(id);
        _puesto(puestoId);
        if (_puestos.any((p) => p['reporta_a_puesto_id'] == puestoId)) {
          throw const OrgException(
            'No se puede eliminar: hay puestos que le reportan. '
            'Reasígnalos primero.',
            codigo: 409,
          );
        }
        _puestos.removeWhere((p) => p['id'] == puestoId);
        return;
    }
    throw OrgException('El mock no implementa DELETE $ruta', codigo: 404);
  }

  // ----------------------------------------------------------- Preparación

  Future<void> _preparar() async {
    _carga ??= _cargar();
    await _carga;
    if (latencia > Duration.zero) await Future<void>.delayed(latencia);
  }

  Future<void> _cargar() async {
    final datos = jsonDecode(await _cargarSeed()) as Map<String, dynamic>;
    List<Map<String, dynamic>> lista(String clave) => [
          for (final e in (datos[clave] as List? ?? const [])) _copia(e),
        ];
    _areas.addAll(lista('areas'));
    _procesos.addAll(lista('procesos'));
    _puestos.addAll(lista('puestos'));
    _sigArea = _maxId(_areas) + 1;
    _sigProceso = _maxId(_procesos) + 1;
    _sigPuesto = _maxId(_puestos) + 1;
  }

  static int _maxId(List<Map<String, dynamic>> l) =>
      l.fold<int>(0, (m, e) => max(m, e['id'] as int));

  List<String> _segmentos(String ruta) {
    const base = '${OrgRutas.base}/';
    if (!ruta.startsWith(base)) {
      throw OrgException('Ruta no soportada por el mock: $ruta', codigo: 404);
    }
    return ruta.substring(base.length).split('/').where((s) => s.isNotEmpty).toList();
  }

  // ------------------------------------------------------------- Listados

  Map<String, dynamic> _listarAreas(Map<String, dynamic> q) {
    var r = _areas.toList();
    final texto = _texto(q['q']);
    if (texto != null) {
      r = r.where((a) => _coincide(texto, [a['nombre'], a['codigo']])).toList();
    }
    if (q['tipo'] != null) r = r.where((a) => a['tipo'] == q['tipo']).toList();
    final padre = _entero(q['area_padre_id']);
    if (padre != null) r = r.where((a) => a['area_padre_id'] == padre).toList();
    if (_booleano(q['solo_raiz'])) {
      r = r.where((a) => a['area_padre_id'] == null).toList();
    }
    r.sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));
    return _paginar(r.map(_copia).toList(), q);
  }

  Map<String, dynamic> _listarProcesos(Map<String, dynamic> q) {
    var r = _procesos.toList();
    final texto = _texto(q['q']);
    if (texto != null) {
      r = r.where((p) => _coincide(texto, [p['nombre'], p['codigo']])).toList();
    }
    r.sort((a, b) => '${a['codigo']}'.compareTo('${b['codigo']}'));
    return _paginar(r.map(_copia).toList(), q);
  }

  Map<String, dynamic> _listarPuestos(Map<String, dynamic> q) {
    var r = _puestos.toList();
    final texto = _texto(q['q']);
    if (texto != null) {
      r = r.where((p) => _coincide(texto, [p['nombre'], p['codigo']])).toList();
    }
    final areaId = _entero(q['area_id']);
    if (areaId != null) {
      final ids = _booleano(q['incluir_subareas'])
          ? _areasDescendientes(areaId)
          : {areaId};
      r = r.where((p) => ids.contains(p['area_id'])).toList();
    }
    if (q['estado'] != null) r = r.where((p) => p['estado'] == q['estado']).toList();
    final jefe = _entero(q['reporta_a_puesto_id']);
    if (jefe != null) r = r.where((p) => p['reporta_a_puesto_id'] == jefe).toList();
    r.sort((a, b) => '${a['codigo']}'.compareTo('${b['codigo']}'));
    return _paginar(r.map(_resumen).toList(), q);
  }

  Map<String, dynamic> _paginar(
    List<Map<String, dynamic>> items,
    Map<String, dynamic> q,
  ) {
    final pagina = max(1, _entero(q['page']) ?? 1);
    final tamano = (_entero(q['size']) ?? 20).clamp(1, 100).toInt();
    final total = items.length;
    final inicio = min((pagina - 1) * tamano, total);
    final fin = min(inicio + tamano, total);
    return {
      'items': items.sublist(inicio, fin),
      'total': total,
      'page': pagina,
      'size': tamano,
      'pages': total == 0 ? 0 : (total / tamano).ceil(),
    };
  }

  // ---------------------------------------------------------- Respuestas

  Map<String, dynamic> _resumen(Map<String, dynamic> p) {
    final area = _buscar(_areas, p['area_id']);
    final jefeId = p['reporta_a_puesto_id'] as int?;
    final jefe = jefeId == null ? null : _buscar(_puestos, jefeId);
    return {
      'id': p['id'],
      'codigo': p['codigo'],
      'nombre': p['nombre'],
      'area_id': p['area_id'],
      'area_nombre': area?['nombre'] ?? '',
      'reporta_a_puesto_id': jefeId,
      'reporta_a_nombre': jefe?['nombre'],
      'estado': p['estado'],
      'tiene_mof': p['mof'] != null,
      'created_at': p['created_at'],
      'updated_at': p['updated_at'],
    };
  }

  Map<String, dynamic> _detalle(Map<String, dynamic> p) => {
        ..._resumen(p),
        'mof': p['mof'] == null ? null : _copia(p['mof']),
        'procesos': _procesosVinculados(p),
      };

  List<Map<String, dynamic>> _procesosVinculados(Map<String, dynamic> p) {
    final r = <Map<String, dynamic>>[];
    for (final v in (p['procesos'] as List? ?? const [])) {
      final vinculo = v as Map;
      final proceso = _buscar(_procesos, vinculo['proceso_id']);
      if (proceso == null) continue;
      r.add({
        'proceso_id': proceso['id'],
        'codigo': proceso['codigo'],
        'nombre': proceso['nombre'],
        'rol': vinculo['rol'] ?? 'participa',
      });
    }
    return r;
  }

  // ------------------------------------------------------------- Escritura

  Map<String, dynamic> _crearPuesto(Map<String, dynamic> b) {
    final nombre = _nombreValido(b['nombre']);
    final areaId = _entero(b['area_id']);
    if (areaId == null) {
      throw const OrgException('area_id: el área es obligatoria.', codigo: 422);
    }
    _area(areaId);
    final jefeId = _entero(b['reporta_a_puesto_id']);
    if (jefeId != null) _jefeExistente(jefeId);
    final codigo = _codigoNuevo(b['codigo'], excluirId: null);
    final procesos = b['procesos'] == null ? <Map<String, dynamic>>[] : _vinculos(b['procesos']);
    final ahora = _ahora();
    final puesto = <String, dynamic>{
      'id': _sigPuesto++,
      'codigo': codigo,
      'nombre': nombre,
      'area_id': areaId,
      'reporta_a_puesto_id': jefeId,
      'estado': b['estado'] ?? 'activo',
      'created_at': ahora,
      'updated_at': ahora,
      'mof': b['mof'] == null ? null : _nuevaMof(_cuerpo(b['mof']), 0),
      'procesos': procesos,
    };
    _puestos.add(puesto);
    return _detalle(puesto);
  }

  Map<String, dynamic> _actualizarPuesto(int id, Map<String, dynamic> b) {
    final p = _puesto(id);

    // 1) Validar todo antes de modificar (para no dejar cambios a medias).
    final nombre = b['nombre'] == null ? null : _nombreValido(b['nombre']);
    final codigo = b['codigo'] == null ? null : _codigoNuevo(b['codigo'], excluirId: id);
    final areaId = _entero(b['area_id']);
    if (areaId != null) _area(areaId);
    final cambiaJefe = b.containsKey('reporta_a_puesto_id');
    final jefeId = _entero(b['reporta_a_puesto_id']);
    if (cambiaJefe && jefeId != null) {
      if (jefeId == id) {
        throw const OrgException('Un puesto no puede reportarse a sí mismo.', codigo: 422);
      }
      _jefeExistente(jefeId);
      if (_subordinados(id).contains(jefeId)) {
        throw const OrgException(
          'Se formaría un ciclo en la línea de mando.',
          codigo: 422,
        );
      }
    }
    final procesos = b['procesos'] == null ? null : _vinculos(b['procesos']);

    // 2) Aplicar.
    if (nombre != null) p['nombre'] = nombre;
    if (codigo != null) p['codigo'] = codigo;
    if (areaId != null) p['area_id'] = areaId;
    if (cambiaJefe) p['reporta_a_puesto_id'] = jefeId;
    if (b['estado'] != null) p['estado'] = b['estado'];
    if (b['mof'] != null) p['mof'] = _nuevaMof(_cuerpo(b['mof']), _versionMof(p));
    if (procesos != null) p['procesos'] = procesos;
    p['updated_at'] = _ahora();
    return _detalle(p);
  }

  Map<String, dynamic> _crearArea(Map<String, dynamic> b) {
    final nombre = _nombreValido(b['nombre']);
    final padre = _entero(b['area_padre_id']);
    if (padre != null) _area(padre);
    final ahora = _ahora();
    final area = <String, dynamic>{
      'id': _sigArea++,
      'nombre': nombre,
      'codigo': b['codigo'],
      'tipo': b['tipo'] ?? 'area',
      'descripcion': b['descripcion'],
      'area_padre_id': padre,
      'activo': b['activo'] ?? true,
      'created_at': ahora,
      'updated_at': ahora,
    };
    _areas.add(area);
    return _copia(area);
  }

  Map<String, dynamic> _crearProceso(Map<String, dynamic> b) {
    final nombre = _nombreValido(b['nombre']);
    final codigo = '${b['codigo'] ?? ''}'.trim();
    if (codigo.isEmpty) {
      throw const OrgException('codigo: es obligatorio.', codigo: 422);
    }
    if (_procesos.any((p) => p['codigo'] == codigo)) {
      throw const OrgException('Ya existe un proceso con ese código.', codigo: 409);
    }
    final ahora = _ahora();
    final proceso = <String, dynamic>{
      'id': _sigProceso++,
      'codigo': codigo,
      'nombre': nombre,
      'descripcion': b['descripcion'],
      'created_at': ahora,
      'updated_at': ahora,
    };
    _procesos.add(proceso);
    return _copia(proceso);
  }

  Map<String, dynamic> _nuevaMof(Map<String, dynamic> m, int versionAnterior) => {
        'mision': m['mision'],
        'funciones_principales': _listaTextos(m['funciones_principales']),
        'responsabilidades': _listaTextos(m['responsabilidades']),
        'competencias_blandas': _listaTextos(m['competencias_blandas']),
        'requisitos_minimos': _listaTextos(m['requisitos_minimos']),
        'requisitos_deseables': _listaTextos(m['requisitos_deseables']),
        'version': versionAnterior + 1,
        'updated_at': _ahora(),
      };

  int _versionMof(Map<String, dynamic> p) =>
      ((p['mof'] as Map?)?['version'] as int?) ?? 0;

  List<Map<String, dynamic>> _vinculos(Object? raw) {
    final r = <Map<String, dynamic>>[];
    for (final v in (raw as List? ?? const [])) {
      final m = _cuerpo(v);
      final procesoId = _entero(m['proceso_id']);
      if (procesoId == null || _buscar(_procesos, procesoId) == null) {
        throw const OrgException('Uno de los procesos MAPRO no existe.', codigo: 422);
      }
      r.add({'proceso_id': procesoId, 'rol': m['rol'] ?? 'participa'});
    }
    return r;
  }

  String _codigoNuevo(Object? valor, {required int? excluirId}) {
    final codigo = '${valor ?? ''}'.trim();
    if (codigo.isEmpty) {
      var n = _puestos.length + 1;
      while (_puestos.any((p) => p['codigo'] == 'P${n.toString().padLeft(4, '0')}')) {
        n++;
      }
      return 'P${n.toString().padLeft(4, '0')}';
    }
    if (_puestos.any((p) => p['codigo'] == codigo && p['id'] != excluirId)) {
      throw OrgException('Ya existe un puesto con el código $codigo.', codigo: 409);
    }
    return codigo;
  }

  String _nombreValido(Object? valor) {
    final nombre = '${valor ?? ''}'.trim();
    if (nombre.isEmpty) {
      throw const OrgException('nombre: el nombre es obligatorio.', codigo: 422);
    }
    if (nombre.length > 150) {
      throw const OrgException('nombre: máximo 150 caracteres.', codigo: 422);
    }
    return nombre;
  }

  void _jefeExistente(int id) {
    if (_buscar(_puestos, id) == null) {
      throw const OrgException('El puesto superior indicado no existe.', codigo: 422);
    }
  }

  Set<int> _subordinados(int id) {
    final r = <int>{};
    final pendientes = <int>[id];
    while (pendientes.isNotEmpty) {
      final jefe = pendientes.removeLast();
      for (final p in _puestos.where((p) => p['reporta_a_puesto_id'] == jefe)) {
        final pid = p['id'] as int;
        if (pid != id && r.add(pid)) pendientes.add(pid);
      }
    }
    return r;
  }

  Set<int> _areasDescendientes(int id) {
    final r = <int>{id};
    final pendientes = <int>[id];
    while (pendientes.isNotEmpty) {
      final actual = pendientes.removeLast();
      for (final a in _areas.where((a) => a['area_padre_id'] == actual)) {
        final aid = a['id'] as int;
        if (r.add(aid)) pendientes.add(aid);
      }
    }
    return r;
  }

  // ------------------------------------------------------------ Auxiliares

  Map<String, dynamic> _area(int id) => _buscar(_areas, id) ??
      (throw const OrgException('El área no existe (o pertenece a otra empresa).', codigo: 404));

  Map<String, dynamic> _proceso(int id) => _buscar(_procesos, id) ??
      (throw const OrgException('El proceso no existe (o pertenece a otra empresa).', codigo: 404));

  Map<String, dynamic> _puesto(int id) => _buscar(_puestos, id) ??
      (throw const OrgException('El puesto no existe (o pertenece a otra empresa).', codigo: 404));

  static Map<String, dynamic>? _buscar(List<Map<String, dynamic>> lista, Object? id) {
    for (final e in lista) {
      if (e['id'] == id) return e;
    }
    return null;
  }

  static int _id(String s) =>
      int.tryParse(s) ?? (throw const OrgException('No existe.', codigo: 404));

  static int? _entero(Object? v) {
    if (v == null) return null;
    if (v is int) return v;
    return int.tryParse('$v');
  }

  static bool _booleano(Object? v) => v == true || '$v' == 'true';

  static Map<String, dynamic> _cuerpo(Object? v) {
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return Map<String, dynamic>.from(v);
    throw const OrgException('El cuerpo de la petición no es válido.', codigo: 422);
  }

  static List<String> _listaTextos(Object? v) => [
        for (final e in (v as List? ?? const [])) '$e',
      ];

  /// Copia profunda para que las pantallas nunca modifiquen el "servidor".
  static Map<String, dynamic> _copia(Object? v) =>
      jsonDecode(jsonEncode(v)) as Map<String, dynamic>;

  static String _ahora() => DateTime.now().toUtc().toIso8601String();

  static String? _texto(Object? v) {
    if (v == null) return null;
    final t = '$v'.trim();
    return t.isEmpty ? null : _normalizar(t);
  }

  static bool _coincide(String texto, List<Object?> campos) =>
      campos.any((c) => c != null && _normalizar('$c').contains(texto));

  /// Minúsculas y sin tildes: "Diseñador" ~ "disenador".
  static String _normalizar(String s) {
    const con = 'áéíóúüñÁÉÍÓÚÜÑ';
    const sin = 'aeiouunaeiouun';
    final b = StringBuffer();
    for (final ch in s.split('')) {
      final i = con.indexOf(ch);
      b.write(i >= 0 ? sin[i] : ch);
    }
    return b.toString().toLowerCase();
  }
}
