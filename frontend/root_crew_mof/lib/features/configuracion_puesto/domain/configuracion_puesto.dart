/// Tipo de respuesta esperada para una pregunta específica del puesto.
enum TipoPreguntaPuesto {
  textoCorto('texto_corto', 'Texto corto'),
  textoLargo('texto_largo', 'Texto largo'),
  siNo('si_no', 'Sí / No'),
  opcionMultiple('opcion_multiple', 'Opción múltiple');

  const TipoPreguntaPuesto(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static TipoPreguntaPuesto desdeApi(String? v) =>
      TipoPreguntaPuesto.values.firstWhere(
        (e) => e.valorApi == v,
        orElse: () => TipoPreguntaPuesto.textoCorto,
      );
}

/// Pregunta adicional que el postulante responde al postular a un puesto.
class PreguntaPuesto {
  const PreguntaPuesto({
    required this.id,
    required this.texto,
    this.tipo = TipoPreguntaPuesto.textoCorto,
    this.obligatoria = true,
    this.opciones = const [],
  });

  final String id;
  final String texto;
  final TipoPreguntaPuesto tipo;
  final bool obligatoria;
  final List<String> opciones;

  PreguntaPuesto copyWith({
    String? id,
    String? texto,
    TipoPreguntaPuesto? tipo,
    bool? obligatoria,
    List<String>? opciones,
  }) =>
      PreguntaPuesto(
        id: id ?? this.id,
        texto: texto ?? this.texto,
        tipo: tipo ?? this.tipo,
        obligatoria: obligatoria ?? this.obligatoria,
        opciones: opciones ?? this.opciones,
      );
}

/// Peso asignado por GDH a un requisito deseable del MOF (0 a 100).
class PesoRequisitoDeseable {
  const PesoRequisitoDeseable({
    required this.requisito,
    required this.peso,
  });

  final String requisito;
  final int peso;

  PesoRequisitoDeseable copyWith({String? requisito, int? peso}) =>
      PesoRequisitoDeseable(
        requisito: requisito ?? this.requisito,
        peso: peso ?? this.peso,
      );
}

/// Configuración de selección de un puesto: pesos de deseables y preguntas.
class ConfiguracionPuesto {
  const ConfiguracionPuesto({
    required this.puestoId,
    this.pesosDeseables = const [],
    this.preguntas = const [],
    this.actualizadoEn,
  });

  final int puestoId;
  final List<PesoRequisitoDeseable> pesosDeseables;
  final List<PreguntaPuesto> preguntas;
  final DateTime? actualizadoEn;

  int get totalPesos => pesosDeseables.fold(0, (suma, item) => suma + item.peso);

  ConfiguracionPuesto copyWith({
    int? puestoId,
    List<PesoRequisitoDeseable>? pesosDeseables,
    List<PreguntaPuesto>? preguntas,
    DateTime? actualizadoEn,
  }) =>
      ConfiguracionPuesto(
        puestoId: puestoId ?? this.puestoId,
        pesosDeseables: pesosDeseables ?? this.pesosDeseables,
        preguntas: preguntas ?? this.preguntas,
        actualizadoEn: actualizadoEn ?? this.actualizadoEn,
      );
}

/// Resumen mínimo de un puesto para seleccionarlo en la configuración.
class PuestoParaConfigurar {
  const PuestoParaConfigurar({
    required this.id,
    required this.codigo,
    required this.nombre,
    required this.areaNombre,
    required this.tieneMof,
  });

  final int id;
  final String codigo;
  final String nombre;
  final String areaNombre;
  final bool tieneMof;
}

/// Requisitos deseables obtenidos desde la ficha MOF del puesto.
class PuestoMofDeseables {
  const PuestoMofDeseables({
    required this.puestoId,
    required this.requisitosDeseables,
    this.versionMof,
  });

  final int puestoId;
  final List<String> requisitosDeseables;
  final int? versionMof;
}
