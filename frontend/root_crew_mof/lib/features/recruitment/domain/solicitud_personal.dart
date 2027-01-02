// S6-N3 · Solicitud de personal (requerimiento) que hace el Gerente de Unidad.
// Campos según la tabla `requerimientos` de la guía (S6-N1, Diego).

/// Estados: borrador → enviada → aprobada | observada (los decide GDH).
enum EstadoSolicitud {
  borrador('borrador', 'Borrador'),
  enviada('enviada', 'Enviada a GDH'),
  aprobada('aprobada', 'Aprobada'),
  observada('observada', 'Observada');

  const EstadoSolicitud(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static EstadoSolicitud desdeApi(String? valor) => EstadoSolicitud.values.firstWhere(
        (e) => e.valorApi == valor,
        orElse: () => EstadoSolicitud.borrador,
      );
}

class SolicitudPersonal {
  const SolicitudPersonal({
    required this.id,
    required this.puestoId,
    required this.puestoNombre,
    required this.motivo,
    required this.cantidad,
    required this.fechaRequerida,
    required this.estado,
    this.areaNombre,
    this.perfilVersion,
    this.solicitanteNombre,
    this.comentarioGdh,
    this.creadoEn,
  });

  /// Identificador que entrega la API (texto, un UUID).
  final String id;
  final int puestoId;
  final String puestoNombre;
  final String? areaNombre;
  final String motivo;
  final int cantidad;
  final DateTime fechaRequerida;
  final EstadoSolicitud estado;

  /// Versión del MOF con la que se pidió (para generar la convocatoria con ese perfil).
  final int? perfilVersion;
  final String? solicitanteNombre;

  /// Comentario obligatorio de GDH cuando observa la solicitud (S6-N5, Isabel).
  final String? comentarioGdh;
  final DateTime? creadoEn;
}

/// Lo que llena el gerente en la pantalla "Solicitar personal".
class NuevaSolicitud {
  const NuevaSolicitud({
    required this.puestoId,
    required this.motivo,
    required this.cantidad,
    required this.fechaRequerida,
    this.perfilVersion,
    this.puestoNombre,
    this.areaNombre,
    this.puestoTieneMof = true,
  });

  final int? puestoId;
  final String motivo;
  final int? cantidad;
  final DateTime? fechaRequerida;
  final int? perfilVersion;

  /// Solo para mostrar (no se envían a la API: el backend los toma del puesto).
  final String? puestoNombre;
  final String? areaNombre;

  /// Sin MOF no se puede generar la convocatoria (S6-N2).
  final bool puestoTieneMof;
}

/// Claves de los errores por campo.
class CampoSolicitud {
  CampoSolicitud._();

  static const puesto = 'puesto';
  static const motivo = 'motivo';
  static const cantidad = 'cantidad';
  static const fecha = 'fecha';
}

const int maxCantidadSolicitud = 50;

/// Valida la solicitud antes de enviarla. [hoy] se recibe para poder probarlo.
Map<String, String> validarSolicitud(NuevaSolicitud s, {required DateTime hoy}) {
  final errores = <String, String>{};

  if (s.puestoId == null) {
    errores[CampoSolicitud.puesto] = 'Elige el puesto que necesitas cubrir.';
  } else if (!s.puestoTieneMof) {
    errores[CampoSolicitud.puesto] =
        'Este puesto aún no tiene perfil (MOF). Pide a GDH que lo complete antes de solicitar.';
  }

  final motivo = s.motivo.trim();
  if (motivo.isEmpty) {
    errores[CampoSolicitud.motivo] = 'Explica por qué necesitas el personal.';
  } else if (motivo.length < 10) {
    errores[CampoSolicitud.motivo] = 'Escribe un poco más (mínimo 10 caracteres).';
  } else if (motivo.length > 1000) {
    errores[CampoSolicitud.motivo] = 'Máximo 1000 caracteres.';
  }

  final cantidad = s.cantidad;
  if (cantidad == null || cantidad < 1) {
    errores[CampoSolicitud.cantidad] = 'Indica cuántas personas (mínimo 1).';
  } else if (cantidad > maxCantidadSolicitud) {
    errores[CampoSolicitud.cantidad] = 'Máximo $maxCantidadSolicitud por solicitud.';
  }

  final fecha = s.fechaRequerida;
  final hoySinHora = DateTime(hoy.year, hoy.month, hoy.day);
  if (fecha == null) {
    errores[CampoSolicitud.fecha] = 'Elige para cuándo necesitas a la persona.';
  } else if (DateTime(fecha.year, fecha.month, fecha.day).isBefore(hoySinHora)) {
    errores[CampoSolicitud.fecha] = 'La fecha no puede ser anterior a hoy.';
  }

  return errores;
}
