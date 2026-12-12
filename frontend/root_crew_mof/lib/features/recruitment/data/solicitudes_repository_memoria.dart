import '../domain/solicitud_personal.dart';
import '../domain/solicitudes_repository.dart';

/// Solicitudes de ejemplo en memoria (mientras no exista la API de Diego, S6-N1).
/// Se pierden al cerrar la app.
class SolicitudesRepositoryMemoria implements SolicitudesRepository {
  SolicitudesRepositoryMemoria({
    this.solicitante,
    bool conEjemplos = false,
    this.latencia = const Duration(milliseconds: 250),
    DateTime Function()? reloj,
  }) : _reloj = reloj ?? DateTime.now {
    if (conEjemplos) _agregarEjemplos();
  }

  final String? solicitante;
  final Duration latencia;
  final DateTime Function() _reloj;
  final List<SolicitudPersonal> _solicitudes = [];
  int _siguienteId = 1;

  @override
  Future<List<SolicitudPersonal>> listarMias() async {
    await _esperar();
    final r = _solicitudes.toList()..sort((a, b) => (int.tryParse(b.id) ?? 0).compareTo(int.tryParse(a.id) ?? 0));
    return r;
  }

  @override
  Future<SolicitudPersonal> enviar(NuevaSolicitud datos) async {
    await _esperar();
    final s = SolicitudPersonal(
      id: '${_siguienteId++}',
      puestoId: datos.puestoId!,
      puestoNombre: datos.puestoNombre ?? 'Puesto ${datos.puestoId}',
      areaNombre: datos.areaNombre,
      motivo: datos.motivo.trim(),
      cantidad: datos.cantidad!,
      fechaRequerida: datos.fechaRequerida!,
      estado: EstadoSolicitud.enviada,
      perfilVersion: datos.perfilVersion,
      solicitanteNombre: solicitante,
      creadoEn: _reloj(),
    );
    _solicitudes.add(s);
    return s;
  }

  Future<void> _esperar() async {
    if (latencia > Duration.zero) await Future<void>.delayed(latencia);
  }

  /// Dos solicitudes ya revisadas por GDH, para ver todos los estados.
  void _agregarEjemplos() {
    final hoy = _reloj();
    _solicitudes.addAll([
      SolicitudPersonal(
        id: '${_siguienteId++}',
        puestoId: 3,
        puestoNombre: 'Community Manager',
        areaNombre: 'Marketing',
        motivo: 'Reemplazo por renuncia de la titular a fin de mes.',
        cantidad: 1,
        fechaRequerida: hoy.add(const Duration(days: 20)),
        estado: EstadoSolicitud.aprobada,
        perfilVersion: 1,
        solicitanteNombre: solicitante,
        creadoEn: hoy.subtract(const Duration(days: 3)),
      ),
      SolicitudPersonal(
        id: '${_siguienteId++}',
        puestoId: 8,
        puestoNombre: 'Agente de Atención',
        areaNombre: 'Atención al Cliente',
        motivo: 'Campaña de verano: aumenta el volumen de consultas.',
        cantidad: 3,
        fechaRequerida: hoy.add(const Duration(days: 30)),
        estado: EstadoSolicitud.observada,
        perfilVersion: 1,
        solicitanteNombre: solicitante,
        comentarioGdh: 'Indica si los puestos son temporales y por cuántos meses.',
        creadoEn: hoy.subtract(const Duration(days: 1)),
      ),
    ]);
  }
}
