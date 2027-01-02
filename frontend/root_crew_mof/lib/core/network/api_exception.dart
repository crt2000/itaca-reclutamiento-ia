/// Error de una llamada a la API (o al mock que la imita).
///
/// [codigo] es el estado HTTP: 0 sin conexión, 401 sesión inválida o vencida,
/// 403 sin permiso, 404 no existe (o es de otra empresa), 409 conflicto,
/// 422 datos inválidos.
class ApiException implements Exception {
  const ApiException(this.mensaje, {this.codigo = 0, this.detalles = const []});

  final String mensaje;
  final int codigo;

  /// Detalles que manda el backend (p. ej. errores por fila de una importación).
  final List<Object?> detalles;

  bool get sinConexion => codigo == 0;
  bool get noAutorizado => codigo == 401;
  bool get prohibido => codigo == 403;

  @override
  String toString() => mensaje;

  /// Mensaje por defecto para un código HTTP cuando el backend no manda uno.
  static String mensajePorCodigo(int codigo) => switch (codigo) {
        0 => 'No se pudo conectar con el servidor. Revisa tu conexión e inténtalo de nuevo.',
        401 => 'Tu sesión no es válida o venció. Vuelve a iniciar sesión.',
        403 => 'No tienes permiso para esta acción.',
        404 => 'No existe o pertenece a otra empresa.',
        409 => 'Conflicto: el registro ya existe o tiene dependencias.',
        422 => 'Hay datos inválidos. Revísalos e inténtalo de nuevo.',
        _ => 'Error del servidor ($codigo). Inténtalo más tarde.',
      };

  /// Lee el mensaje del cuerpo de error. Acepta los dos formatos del backend:
  ///  - `{"error": {"codigo", "mensaje", "detalles"}}` (formato normalizado de Dandy)
  ///  - `{"detail": "texto"}` o `{"detail": [{"msg": ...}]}` (FastAPI por defecto)
  factory ApiException.desdeRespuesta(int codigo, Object? cuerpo) {
    String? mensaje;
    var detalles = const <Object?>[];
    if (cuerpo is Map) {
      final error = cuerpo['error'];
      if (error is Map) {
        final m = error['mensaje'];
        if (m is String && m.isNotEmpty) mensaje = m;
        final d = error['detalles'];
        if (d is List) detalles = List<Object?>.unmodifiable(d);
      }
      final detail = cuerpo['detail'];
      if (mensaje == null && detail is String && detail.isNotEmpty) mensaje = detail;
      if (mensaje == null && detail is List && detail.isNotEmpty) {
        mensaje = detail.map((d) => d is Map ? '${d['msg'] ?? d}' : '$d').join('\n');
      }
    }
    return ApiException(
      mensaje ?? mensajePorCodigo(codigo),
      codigo: codigo,
      detalles: detalles,
    );
  }
}

/// Texto para mostrar al usuario a partir de cualquier error.
String mensajeParaUsuario(Object error) => error is ApiException
    ? error.mensaje
    : 'Ocurrió un error inesperado. Inténtalo de nuevo.';
