/// Estados de una convocatoria (S6-N2, Dandy):
/// borrador → en_revision → publicada. GDH puede devolver una en revisión a borrador.
enum EstadoConvocatoria {
  borrador('borrador', 'Borrador'),
  enRevision('en_revision', 'En revisión'),
  publicada('publicada', 'Publicada');

  const EstadoConvocatoria(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static EstadoConvocatoria desdeApi(String? v) =>
      EstadoConvocatoria.values.firstWhere((e) => e.valorApi == v,
          orElse: () => EstadoConvocatoria.borrador);
}

/// Convocatoria generada a partir de una solicitud de personal aprobada.
/// Los textos son texto plano (con saltos de línea y emojis): no son HTML.
class Convocatoria {
  const Convocatoria({
    required this.id,
    required this.requerimientoId,
    required this.puestoNombre,
    required this.estado,
    required this.titulo,
    required this.textoRedes,
    required this.textoBolsa,
    this.cantidad = 1,
    this.fechaRequerida,
    this.perfilVersion,
    this.perfilActualVersion,
    this.perfilDesactualizado = false,
    this.generador,
    this.editado = false,
    this.comentarioRevision,
    this.publicadaEn,
    this.creada,
    this.actualizada,
  });

  /// UUID en texto (no se convierte a número).
  final String id;
  final String requerimientoId;
  final String puestoNombre;
  final EstadoConvocatoria estado;
  final String titulo;
  final String textoRedes;
  final String textoBolsa;
  final int cantidad;
  final DateTime? fechaRequerida;

  /// Versión del perfil con la que se generó y la vigente hoy.
  final int? perfilVersion;
  final int? perfilActualVersion;

  /// El perfil (MOF) cambió después de la solicitud: GDH debe revisarlo antes de publicar.
  final bool perfilDesactualizado;

  /// Con qué se generaron los textos ("plantilla" hoy; IA más adelante).
  final String? generador;

  /// GDH cambió algún texto.
  final bool editado;

  /// Comentario de GDH al devolver la convocatoria a borrador.
  final String? comentarioRevision;
  final DateTime? publicadaEn;
  final DateTime? creada;
  final DateTime? actualizada;

  bool get publicada => estado == EstadoConvocatoria.publicada;

  /// Se puede editar mientras no esté publicada (publicada es final).
  bool get editable => !publicada;

  Convocatoria copyWith({
    EstadoConvocatoria? estado,
    String? titulo,
    String? textoRedes,
    String? textoBolsa,
    bool? editado,
    String? comentarioRevision,
    bool limpiarComentario = false,
    DateTime? publicadaEn,
    DateTime? actualizada,
  }) {
    return Convocatoria(
      id: id,
      requerimientoId: requerimientoId,
      puestoNombre: puestoNombre,
      estado: estado ?? this.estado,
      titulo: titulo ?? this.titulo,
      textoRedes: textoRedes ?? this.textoRedes,
      textoBolsa: textoBolsa ?? this.textoBolsa,
      cantidad: cantidad,
      fechaRequerida: fechaRequerida,
      perfilVersion: perfilVersion,
      perfilActualVersion: perfilActualVersion,
      perfilDesactualizado: perfilDesactualizado,
      generador: generador,
      editado: editado ?? this.editado,
      comentarioRevision:
          limpiarComentario ? null : (comentarioRevision ?? this.comentarioRevision),
      publicadaEn: publicadaEn ?? this.publicadaEn,
      creada: creada,
      actualizada: actualizada ?? this.actualizada,
    );
  }
}
