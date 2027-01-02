// S7-3 · Portal móvil del postulante (Dayana).
// Lo que el postulante ve de una convocatoria publicada, sin iniciar sesión.

/// Tipo de respuesta de una pregunta del puesto.
/// Mismos valores que la configuración del puesto de Edu (S8-5).
enum TipoPregunta {
  textoCorto('texto_corto'),
  textoLargo('texto_largo'),
  siNo('si_no'),
  opcionMultiple('opcion_multiple');

  const TipoPregunta(this.valorApi);

  final String valorApi;

  static TipoPregunta desdeApi(String? v) => TipoPregunta.values.firstWhere(
        (t) => t.valorApi == v,
        orElse: () => TipoPregunta.textoCorto,
      );
}

/// Pregunta específica del puesto que responde el postulante.
class PreguntaPostulacion {
  const PreguntaPostulacion({
    required this.id,
    required this.texto,
    this.tipo = TipoPregunta.textoCorto,
    this.obligatoria = true,
    this.opciones = const [],
  });

  final String id;
  final String texto;
  final TipoPregunta tipo;
  final bool obligatoria;

  /// Solo para [TipoPregunta.opcionMultiple].
  final List<String> opciones;
}

/// Texto del consentimiento para el tratamiento de datos (Ley N.º 29733).
/// Se guarda la [version] que aceptó el postulante.
class Consentimiento {
  const Consentimiento({required this.version, required this.texto});

  final String version;
  final String texto;
}

/// Convocatoria publicada, vista desde el portal público.
class OfertaPublica {
  const OfertaPublica({
    required this.id,
    required this.titulo,
    required this.puesto,
    required this.empresa,
    required this.descripcion,
    required this.consentimiento,
    this.unidad,
    this.ubicacion,
    this.modalidad,
    this.vacantes = 1,
    this.publicadaEn,
    this.cierraEn,
    this.preguntas = const [],
  });

  /// id de la convocatoria (texto, como en la API de convocatorias).
  final String id;
  final String titulo;
  final String puesto;
  final String empresa;
  final String? unidad;
  final String? ubicacion;
  final String? modalidad;
  final int vacantes;

  /// Texto completo del aviso (el "texto para bolsa" que publicó GDH). Texto plano.
  final String descripcion;
  final DateTime? publicadaEn;
  final DateTime? cierraEn;
  final List<PreguntaPostulacion> preguntas;
  final Consentimiento consentimiento;

  /// "Marketing · Piura · Presencial"
  String get resumen => [
        if (unidad != null) unidad!,
        if (ubicacion != null) ubicacion!,
        if (modalidad != null) modalidad!,
      ].join(' · ');
}
