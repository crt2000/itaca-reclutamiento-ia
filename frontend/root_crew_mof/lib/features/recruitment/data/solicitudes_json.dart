import '../domain/solicitud_personal.dart';

/// JSON <-> entidades. Contrato PROPUESTO en docs/recruitment/CONTRATO_SOLICITUD_PERSONAL.md:
/// si Diego publica otro formato (S6-N1), solo se ajusta este archivo y las rutas.
class SolicitudesJson {
  SolicitudesJson._();

  static const base = '/api/v1/requerimientos';
  static String enviar(int id) => '$base/$id/enviar';

  static SolicitudPersonal solicitud(Map<String, dynamic> j) => SolicitudPersonal(
        id: _entero(j['id']) ?? 0,
        puestoId: _entero(j['puesto_id']) ?? 0,
        puestoNombre: '${j['puesto_nombre'] ?? ''}',
        areaNombre: j['area_nombre'] as String?,
        motivo: '${j['motivo'] ?? ''}',
        cantidad: _entero(j['cantidad']) ?? 1,
        fechaRequerida: DateTime.tryParse('${j['fecha_requerida']}') ?? DateTime.now(),
        estado: EstadoSolicitud.desdeApi(j['estado'] as String?),
        perfilVersion: _entero(j['perfil_version']),
        solicitanteNombre: j['solicitante_nombre'] as String?,
        comentarioGdh: j['comentario_gdh'] as String?,
        creadoEn: j['created_at'] is String ? DateTime.tryParse(j['created_at'] as String)?.toLocal() : null,
      );

  /// Cuerpo de POST /requerimientos.
  static Map<String, dynamic> crear(NuevaSolicitud s) => {
        'puesto_id': s.puestoId,
        'motivo': s.motivo.trim(),
        'cantidad': s.cantidad,
        'fecha_requerida': fecha(s.fechaRequerida!),
        'perfil_version': s.perfilVersion,
      };

  /// "2027-01-15"
  static String fecha(DateTime f) =>
      '${f.year.toString().padLeft(4, '0')}-${f.month.toString().padLeft(2, '0')}-${f.day.toString().padLeft(2, '0')}';

  static Map<String, dynamic> mapa(Object? v) {
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return Map<String, dynamic>.from(v);
    throw const FormatException('Se esperaba un objeto JSON');
  }

  static int? _entero(Object? v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v);
    return null;
  }
}
