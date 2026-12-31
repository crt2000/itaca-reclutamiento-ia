import 'dart:typed_data';

/// Lo que los repositorios necesitan para hablar con el backend.
///
/// Lo implementan:
///  - [HttpCliente]: el backend real (FastAPI).
///  - `MockServidor`: el mismo contrato en memoria (datos de ejemplo).
///
/// Las respuestas son el JSON tal cual (Map / List). Los errores llegan como
/// `ApiException` con el código HTTP.
abstract interface class ApiCliente {
  Future<dynamic> get(String ruta, {Map<String, dynamic>? query});

  Future<dynamic> post(String ruta, {Object? body});

  Future<dynamic> patch(String ruta, {Object? body});

  Future<dynamic> put(String ruta, {Object? body});

  Future<void> delete(String ruta);

  Future<dynamic> subirArchivo(
    String ruta, {
    required String nombreArchivo,
    required Uint8List bytes,
    String campo = 'archivo',
  });

  Future<Uint8List> descargar(String ruta, {Map<String, dynamic>? query});
}

/// Rutas de la API (prefijo /api/v1, igual que el backend de Dandy).
class Rutas {
  Rutas._();

  static const base = '/api/v1';

  // auth_tenant (backend de Diego: docs/auth_tenant/IMPLEMENTACION.md)
  static const login = '$base/auth/login';
  static const refresh = '$base/auth/refresh';
  static const logout = '$base/auth/logout';
  static const activar = '$base/auth/activar';
  static const empresas = '$base/tenants';
  static String empresa(String id) => '$empresas/$id';
  static String administrador(String empresaId) => '${empresa(empresaId)}/administrador';
  static String licencia(String empresaId) => '${empresa(empresaId)}/licencia';
  static const usuarios = '$base/usuarios';
  static String usuario(String id) => '$usuarios/$id';

  // org_mof · importación/exportación (Dandy, ya implementado)
  static const plantilla = '$base/org/importacion/plantilla';
  static const vistaPrevia = '$base/org/importacion/vista-previa';
  static String lote(String id) => '$base/org/importacion/$id';
  static String confirmarLote(String id) => '${lote(id)}/confirmar';
  static const exportacion = '$base/org/exportacion';

  // org_chart · auditoría (backend de Diego)
  static const auditoria = '$base/org/auditoria';

  // Validación del organigrama por unidad (Diego, PR #3)
  static const organigramaEstado = '$base/org/organigrama/estado';
  static const organigramaValidar = '$base/org/organigrama/validar';

  // Áreas y puestos (Dandy): lo que guarda el constructor del organigrama
  static const areas = '$base/org/areas';
  static String area(int id) => '$areas/$id';
  static const puestos = '$base/org/puestos';
  static String puesto(int id) => '$puestos/$id';

  // reclutamiento · solicitudes de personal (contrato propuesto)
  static const requerimientos = '$base/requerimientos';
  static String aprobarRequerimiento(String id) => '$requerimientos/$id/aprobar';
  static String observarRequerimiento(String id) => '$requerimientos/$id/observar';

  // reclutamiento · convocatorias (Dandy, S6-N2)
  static const convocatorias = '$base/convocatorias';
  static String convocatoria(String id) => '$convocatorias/$id';
  static String regenerarConvocatoria(String id) => '${convocatoria(id)}/regenerar';
  static String enviarRevisionConvocatoria(String id) => '${convocatoria(id)}/enviar-revision';
  static String devolverConvocatoria(String id) => '${convocatoria(id)}/devolver';
  static String publicarConvocatoria(String id) => '${convocatoria(id)}/publicar';

  // reclutamiento · indicadores del proceso (Dandy, S9-2)
  static const indicadores = '$base/indicadores';
}
