/// Etapas que ve el postulante. Son solo estas cuatro, en este orden.
enum EtapaPostulacion {
  recibida(
    'recibida',
    'Recibida',
    'Recibimos tu postulación correctamente.',
  ),
  enRevision(
    'en_revision',
    'En revisión',
    'El equipo de Gestión de Desarrollo Humano está revisando tu perfil.',
  ),
  entrevista(
    'entrevista',
    'Entrevista',
    'Pasaste a la etapa de entrevista. Te contactaremos para coordinar.',
  ),
  finalizada(
    'finalizada',
    'Finalizada',
    'El proceso de selección terminó. Gracias por postular.',
  );

  const EtapaPostulacion(this.valorApi, this.etiqueta, this.descripcion);

  final String valorApi;
  final String etiqueta;

  /// Texto público: explica la etapa sin dar puntajes ni opiniones internas.
  final String descripcion;

  static EtapaPostulacion desdeApi(String? v) => EtapaPostulacion.values
      .firstWhere((e) => e.valorApi == v, orElse: () => EtapaPostulacion.recibida);
}

/// Lo único que el postulante puede ver de su postulación.
///
/// A propósito NO tiene campos de puntaje, ranking ni comentarios de GDH: si el
/// backend los enviara, esta pantalla no tiene dónde mostrarlos.
class SeguimientoPostulacion {
  const SeguimientoPostulacion({
    required this.codigo,
    required this.puesto,
    required this.etapa,
    this.empresa,
    this.fechas = const {},
  });

  final String codigo;
  final String puesto;
  final String? empresa;
  final EtapaPostulacion etapa;

  /// Fecha en que se llegó a cada etapa (solo las ya alcanzadas).
  final Map<EtapaPostulacion, DateTime> fechas;
}
