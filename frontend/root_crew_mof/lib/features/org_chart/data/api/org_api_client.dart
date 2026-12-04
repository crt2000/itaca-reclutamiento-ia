/// Cliente HTTP mínimo. Lo implementan:
///  - [OrgDioApiClient]: llama al backend real (FastAPI de Dandy).
///  - [OrgMockApi]: responde lo mismo, pero en memoria con assets/mock.
///
/// Las respuestas son el JSON tal cual (Map / List), igual que en el OpenAPI.
abstract interface class OrgApiClient {
  Future<dynamic> get(String ruta, {Map<String, dynamic>? query});

  Future<dynamic> post(String ruta, {Object? body});

  Future<dynamic> patch(String ruta, {Object? body});

  Future<dynamic> put(String ruta, {Object? body});

  Future<void> delete(String ruta);
}

/// Rutas de S4_Dandy_API.json.
class OrgRutas {
  OrgRutas._();

  static const base = '/api/v1/org';
  static const areas = '$base/areas';
  static const procesos = '$base/procesos';
  static const puestos = '$base/puestos';

  static String puesto(int id) => '$puestos/$id';
  static String mof(int puestoId) => '$puestos/$puestoId/mof';
}
