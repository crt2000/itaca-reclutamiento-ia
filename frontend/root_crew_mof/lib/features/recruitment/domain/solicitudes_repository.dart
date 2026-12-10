import 'solicitud_personal.dart';

/// Solicitudes de personal del usuario que inició sesión.
/// Implementaciones: [SolicitudesRepositoryApi] (backend, S6-N1 de Diego) y
/// [SolicitudesRepositoryMemoria] (datos de ejemplo).
abstract interface class SolicitudesRepository {
  /// Solicitudes hechas por el usuario actual, más recientes primero.
  Future<List<SolicitudPersonal>> listarMias();

  /// Crea la solicitud y la envía a GDH (queda en estado "enviada").
  Future<SolicitudPersonal> enviar(NuevaSolicitud datos);
}
