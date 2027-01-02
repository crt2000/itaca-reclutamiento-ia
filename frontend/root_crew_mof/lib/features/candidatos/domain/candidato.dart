// S8-4 · Detalle del candidato (Dayana).
// Lo que GDH necesita para revisar a un postulante: sus datos, su CV ya leído
// (S8-1), sus respuestas y el porqué de cada punto del puntaje (S8-2).

/// Decisión humana de GDH (S8-3). La IA nunca la toma: solo ordena y explica.
enum DecisionGdh {
  pendiente('pendiente', 'Pendiente de revisión'),
  pasa('pasa', 'Pasa'),
  noPasa('no_pasa', 'No pasa');

  const DecisionGdh(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static DecisionGdh desdeApi(String? v) =>
      DecisionGdh.values.firstWhere((d) => d.valorApi == v, orElse: () => DecisionGdh.pendiente);
}

enum TipoCriterio {
  minimo('minimo', 'Requisito mínimo'),
  deseable('deseable', 'Requisito deseable');

  const TipoCriterio(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static TipoCriterio desdeApi(String? v) =>
      TipoCriterio.values.firstWhere((t) => t.valorApi == v, orElse: () => TipoCriterio.deseable);
}

/// Los mínimos se marcan "cumple / no cumple"; los deseables suman según su peso.
enum ResultadoCriterio {
  cumple('cumple', 'Cumple'),
  parcial('parcial', 'Cumple en parte'),
  noCumple('no_cumple', 'No cumple'),
  sinEvidencia('sin_evidencia', 'Sin evidencia');

  const ResultadoCriterio(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static ResultadoCriterio desdeApi(String? v) => ResultadoCriterio.values
      .firstWhere((r) => r.valorApi == v, orElse: () => ResultadoCriterio.sinEvidencia);
}

/// Un requisito del perfil (MOF) evaluado, con su porqué.
class CriterioEvaluado {
  const CriterioEvaluado({
    required this.requisito,
    required this.tipo,
    required this.resultado,
    required this.puntos,
    required this.peso,
    required this.explicacion,
    this.evidencia,
  });

  final String requisito;
  final TipoCriterio tipo;
  final ResultadoCriterio resultado;

  /// Puntos obtenidos sobre [peso] (los pesos de todos los criterios suman 100).
  final double puntos;
  final double peso;

  /// Por qué se dio ese resultado (texto de la IA).
  final String explicacion;

  /// Fragmento del CV o de una respuesta que lo sustenta.
  final String? evidencia;

  double get proporcion => peso <= 0 ? 0 : (puntos / peso).clamp(0, 1).toDouble();
}

/// Resultado del motor de puntaje explicable (S8-2, Diego).
class Evaluacion {
  const Evaluacion({
    required this.puntaje,
    required this.criterios,
    this.resumen,
    this.rubricaVersion,
    this.modelo,
    this.evaluadaEn,
    this.alertas = const [],
  });

  /// 0 a 100.
  final int puntaje;
  final List<CriterioEvaluado> criterios;
  final String? resumen;

  /// Para saber con qué reglas y modelo se calculó (trazabilidad).
  final String? rubricaVersion;
  final String? modelo;
  final DateTime? evaluadaEn;

  /// Avisos para GDH, p. ej. texto oculto en el CV que se ignoró (S8-1).
  final List<String> alertas;

  List<CriterioEvaluado> get minimos =>
      criterios.where((c) => c.tipo == TipoCriterio.minimo).toList();

  List<CriterioEvaluado> get deseables =>
      criterios.where((c) => c.tipo == TipoCriterio.deseable).toList();

  bool get cumpleMinimos => minimos.every((c) => c.resultado == ResultadoCriterio.cumple);

  int get minimosNoCumplidos =>
      minimos.where((c) => c.resultado != ResultadoCriterio.cumple).length;
}

class ExperienciaLaboral {
  const ExperienciaLaboral({
    required this.cargo,
    required this.empresa,
    this.periodo,
    this.descripcion,
  });

  final String cargo;
  final String empresa;

  /// "Mar 2022 – Dic 2024 (2 años 9 meses)"
  final String? periodo;
  final String? descripcion;
}

class Formacion {
  const Formacion({required this.titulo, required this.institucion, this.periodo});

  final String titulo;
  final String institucion;
  final String? periodo;
}

/// CV convertido a datos comparables (S8-1, Dandy).
class CvEstructurado {
  const CvEstructurado({
    this.experiencia = const [],
    this.formacion = const [],
    this.conocimientos = const [],
    this.idiomas = const [],
  });

  final List<ExperienciaLaboral> experiencia;
  final List<Formacion> formacion;
  final List<String> conocimientos;
  final List<String> idiomas;

  bool get vacio =>
      experiencia.isEmpty && formacion.isEmpty && conocimientos.isEmpty && idiomas.isEmpty;
}

class RespuestaCandidato {
  const RespuestaCandidato({required this.pregunta, required this.respuesta});

  final String pregunta;
  final String respuesta;
}

/// Fila de la lista de candidatos de una convocatoria.
class CandidatoResumen {
  const CandidatoResumen({
    required this.id,
    required this.codigo,
    required this.nombreCompleto,
    required this.decision,
    this.puntaje,
    this.cumpleMinimos,
    this.postuladoEn,
  });

  final String id;
  final String codigo;
  final String nombreCompleto;
  final DecisionGdh decision;

  /// null = todavía no se evaluó.
  final int? puntaje;
  final bool? cumpleMinimos;
  final DateTime? postuladoEn;
}

/// Todo lo de un candidato para la pantalla de detalle.
class Candidato {
  const Candidato({
    required this.id,
    required this.codigo,
    required this.convocatoriaId,
    required this.puesto,
    required this.nombres,
    required this.apellidos,
    required this.email,
    required this.telefono,
    required this.tipoDocumento,
    required this.numeroDocumento,
    required this.cvNombre,
    this.ciudad,
    this.fuente,
    this.postuladoEn,
    this.cvTamanoBytes,
    this.consentimientoVersion,
    this.respuestas = const [],
    this.cv,
    this.evaluacion,
    this.decision = DecisionGdh.pendiente,
    this.comentarioDecision,
    this.decididoPor,
    this.decididoEn,
  });

  final String id;
  final String codigo;
  final String convocatoriaId;
  final String puesto;
  final String nombres;
  final String apellidos;
  final String email;
  final String telefono;
  final String tipoDocumento;
  final String numeroDocumento;
  final String? ciudad;

  /// De dónde llegó (linkedin, facebook...), del enlace público S7-1.
  final String? fuente;
  final DateTime? postuladoEn;
  final String cvNombre;
  final int? cvTamanoBytes;
  final String? consentimientoVersion;
  final List<RespuestaCandidato> respuestas;

  /// null = el CV todavía no se procesó.
  final CvEstructurado? cv;

  /// null = todavía no se evaluó.
  final Evaluacion? evaluacion;
  final DecisionGdh decision;
  final String? comentarioDecision;
  final String? decididoPor;
  final DateTime? decididoEn;

  String get nombreCompleto => '$nombres $apellidos'.trim();

  String get iniciales {
    String inicial(String s) => s.trim().isEmpty ? '' : s.trim()[0].toUpperCase();
    return '${inicial(nombres)}${inicial(apellidos)}';
  }
}
