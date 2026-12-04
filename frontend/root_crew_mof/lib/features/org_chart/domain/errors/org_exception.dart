/// Error del módulo org_chart, con el código HTTP cuando viene de la API
/// (404 no existe / otra empresa, 409 conflicto, 422 datos inválidos, 0 sin conexión).
class OrgException implements Exception {
  const OrgException(this.mensaje, {this.codigo = 0});

  final String mensaje;
  final int codigo;

  @override
  String toString() => mensaje;
}

String mensajeDeError(Object error) => error is OrgException
    ? error.mensaje
    : 'Ocurrió un error inesperado: $error';
