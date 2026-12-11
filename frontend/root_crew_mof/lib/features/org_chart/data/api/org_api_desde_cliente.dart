import '../../../../core/network/api_cliente.dart';
import '../../../../core/network/api_exception.dart';
import '../../domain/errors/org_exception.dart';
import 'org_api_client.dart';

/// S6-A5: perfiles de puesto sobre el cliente HTTP común de la app
/// ([ApiCliente] de `core/network`, el mismo que usan login, usuarios y auditoría).
///
/// Así los puestos heredan, sin código propio:
///  - el token vigente de la sesión (`Authorization: Bearer ...`), que
///    `SesionController` renueva antes de que venza;
///  - el cierre de sesión cuando el servidor responde 401;
///  - la lectura de errores en los dos formatos del backend:
///    `{"error": {"mensaje": ...}}` (actual) y `{"detail": ...}` (FastAPI).
///
/// Solo traduce [ApiException] a [OrgException], que es lo que esperan las
/// pantallas de puestos.
class OrgApiDesdeCliente implements OrgApiClient {
  OrgApiDesdeCliente(this._cliente);

  final ApiCliente _cliente;

  @override
  Future<dynamic> get(String ruta, {Map<String, dynamic>? query}) =>
      _traducir(() => _cliente.get(ruta, query: query));

  @override
  Future<dynamic> post(String ruta, {Object? body}) =>
      _traducir(() => _cliente.post(ruta, body: body));

  @override
  Future<dynamic> patch(String ruta, {Object? body}) =>
      _traducir(() => _cliente.patch(ruta, body: body));

  @override
  Future<dynamic> put(String ruta, {Object? body}) =>
      _traducir(() => _cliente.put(ruta, body: body));

  @override
  Future<void> delete(String ruta) => _traducir(() => _cliente.delete(ruta));

  static Future<T> _traducir<T>(Future<T> Function() llamada) async {
    try {
      return await llamada();
    } on ApiException catch (e) {
      throw OrgException(e.mensaje, codigo: e.codigo);
    }
  }
}
