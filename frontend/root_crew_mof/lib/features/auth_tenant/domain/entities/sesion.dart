import 'usuario.dart';

/// Sesión iniciada. Vive SOLO en memoria: no se guarda en el navegador ni en
/// el dispositivo, así un token no queda expuesto si alguien abre la app después.
class Sesion {
  const Sesion({
    required this.usuario,
    required this.tenantNombre,
    required this.accessToken,
    required this.refreshToken,
    required this.expiraEn,
  });

  final Usuario usuario;

  /// Nombre de la empresa del usuario (para mostrarlo en el menú).
  final String tenantNombre;

  final String accessToken;
  final String refreshToken;

  /// Momento en que vence el access token.
  final DateTime expiraEn;

  String get tenantId => usuario.tenantId;
}
