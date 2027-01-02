enum AccionAuditoria {
  crear('crear', 'Creó'),
  editar('editar', 'Editó'),
  eliminar('eliminar', 'Eliminó'),
  validar('validar', 'Validó'),
  importar('importar', 'Importó');

  const AccionAuditoria(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static AccionAuditoria desdeApi(String? v) =>
      AccionAuditoria.values.firstWhere((a) => a.valorApi == v, orElse: () => AccionAuditoria.editar);
}

enum EntidadAuditoria {
  area('area', 'Área'),
  puesto('puesto', 'Puesto'),
  organigrama('organigrama', 'Organigrama'),
  requerimiento('requerimiento', 'Solicitud de personal');

  const EntidadAuditoria(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static EntidadAuditoria desdeApi(String? v) =>
      EntidadAuditoria.values.firstWhere((e) => e.valorApi == v, orElse: () => EntidadAuditoria.puesto);
}

/// Un cambio registrado: quién, cuándo, sobre qué, qué campo y valores.
class RegistroAuditoria {
  const RegistroAuditoria({
    required this.id,
    required this.fecha,
    required this.usuarioNombre,
    required this.accion,
    required this.entidad,
    required this.entidadNombre,
    this.usuarioId,
    this.entidadId,
    this.campo,
    this.valorAnterior,
    this.valorNuevo,
  });

  final String id;
  final DateTime fecha;
  final String? usuarioId;
  final String usuarioNombre;
  final AccionAuditoria accion;
  final EntidadAuditoria entidad;
  final String? entidadId;
  final String entidadNombre;

  /// Campo modificado (null en altas y bajas).
  final String? campo;
  final String? valorAnterior;
  final String? valorNuevo;

  static const _etiquetas = {
    'codigo': 'Código',
    'area': 'Área',
    'area_padre': 'Área padre',
    'mision': 'Misión',
    'requisitos_minimos': 'Requisitos mínimos',
    'procesos_mapro': 'Procesos MAPRO',
  };

  /// "reporta_a" -> "Reporta a"; "area_padre" -> "Área padre".
  String? get campoLegible {
    final c = campo;
    if (c == null || c.isEmpty) return null;
    final conocida = _etiquetas[c];
    if (conocida != null) return conocida;
    final t = c.replaceAll('_', ' ');
    return t[0].toUpperCase() + t.substring(1);
  }
}

class FiltroAuditoria {
  const FiltroAuditoria({
    this.usuario,
    this.entidad,
    this.accion,
    this.desde,
    this.hasta,
  });

  /// Texto que se busca en el nombre del usuario.
  final String? usuario;
  final EntidadAuditoria? entidad;
  final AccionAuditoria? accion;
  final DateTime? desde;
  final DateTime? hasta;

  bool get vacio =>
      (usuario == null || usuario!.isEmpty) &&
      entidad == null &&
      accion == null &&
      desde == null &&
      hasta == null;
}
