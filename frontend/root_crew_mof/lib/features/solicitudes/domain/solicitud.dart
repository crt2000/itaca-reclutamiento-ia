/// Estados de una solicitud de personal (requerimiento).
///
/// borrador → enviada → aprobada | observada. Una observada vuelve a
/// enviada cuando el gerente la corrige.
enum EstadoSolicitud {
  borrador('borrador', 'Borrador'),
  enviada('enviada', 'Por revisar'),
  aprobada('aprobada', 'Aprobada'),
  observada('observada', 'Observada'),
  cancelada('cancelada', 'Cancelada');

  const EstadoSolicitud(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static EstadoSolicitud desdeApi(String? v) =>
      EstadoSolicitud.values.firstWhere((e) => e.valorApi == v,
          orElse: () => EstadoSolicitud.enviada);
}

/// Solicitud de personal que un gerente hace para un puesto de su unidad.
class Solicitud {
  const Solicitud({
    required this.id,
    required this.puestoId,
    required this.puestoNombre,
    required this.solicitanteNombre,
    required this.motivo,
    required this.cantidad,
    required this.estado,
    this.unidadNombre,
    this.solicitanteId,
    this.fechaRequerida,
    this.perfilVersion,
    this.comentarioGdh,
    this.creada,
    this.actualizada,
  });

  final String id;
  final int puestoId;
  final String puestoNombre;
  final String? unidadNombre;
  final String? solicitanteId;
  final String solicitanteNombre;
  final String motivo;
  final int cantidad;
  final DateTime? fechaRequerida;

  /// Versión del perfil (MOF) con la que se pidió.
  final int? perfilVersion;
  final EstadoSolicitud estado;

  /// Comentario de GDH al aprobar u observar.
  final String? comentarioGdh;
  final DateTime? creada;
  final DateTime? actualizada;

  bool get porRevisar => estado == EstadoSolicitud.enviada;
}
