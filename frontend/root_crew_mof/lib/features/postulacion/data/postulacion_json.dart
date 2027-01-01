import 'dart:convert';

import '../domain/oferta_publica.dart';
import '../domain/postulacion.dart';

/// JSON <-> entidades del portal público.
/// Contrato PROPUESTO: docs/postulacion/CONTRATO_API_POSTULACION.md (S7-2, Diego).
class PostulacionJson {
  PostulacionJson._();

  static const base = '/api/v1/public/convocatorias';
  static String rutaOferta(String id) => '$base/$id';
  static String rutaPostular(String id) => '$base/$id/postulaciones';

  static OfertaPublica ofertaDesde(Map<String, dynamic> j) {
    final consentimiento = j['consentimiento'];
    final preguntas = j['preguntas'];
    return OfertaPublica(
      id: '${j['id']}',
      titulo: '${j['titulo'] ?? j['puesto'] ?? ''}',
      puesto: '${j['puesto'] ?? ''}',
      empresa: '${j['empresa'] ?? ''}',
      unidad: j['unidad'] as String?,
      ubicacion: j['ubicacion'] as String?,
      modalidad: j['modalidad'] as String?,
      vacantes: (j['vacantes'] as num?)?.toInt() ?? 1,
      descripcion: '${j['descripcion'] ?? ''}',
      publicadaEn: _fecha(j['publicada_en']),
      cierraEn: _fecha(j['cierra_en']),
      preguntas: preguntas is List
          ? [for (final p in preguntas) pregunta(mapa(p))]
          : const [],
      consentimiento: consentimiento is Map
          ? Consentimiento(
              version: '${consentimiento['version'] ?? ''}',
              texto: '${consentimiento['texto'] ?? ''}',
            )
          : const Consentimiento(version: '', texto: ''),
    );
  }

  static PreguntaPostulacion pregunta(Map<String, dynamic> j) => PreguntaPostulacion(
        id: '${j['id']}',
        texto: '${j['texto'] ?? ''}',
        tipo: TipoPregunta.desdeApi(j['tipo'] as String?),
        obligatoria: j['obligatoria'] as bool? ?? true,
        opciones: j['opciones'] is List
            ? [for (final o in j['opciones'] as List) '$o']
            : const [],
      );

  /// Campo `datos` (texto JSON) del formulario multipart.
  static Map<String, dynamic> datos(NuevaPostulacion p) => {
        'nombres': p.datos.nombres.trim(),
        'apellidos': p.datos.apellidos.trim(),
        'tipo_documento': p.datos.tipoDocumento.valorApi,
        'numero_documento': p.datos.numeroDocumento.trim(),
        'email': p.datos.email.trim(),
        'telefono': p.datos.telefono.replaceAll(RegExp(r'[\s-]'), ''),
        'ciudad': p.datos.ciudad.trim().isEmpty ? null : p.datos.ciudad.trim(),
        'respuestas': [
          for (final r in p.respuestas.entries)
            {'pregunta_id': r.key, 'respuesta': r.value.trim()},
        ],
        'consentimiento': {
          'aceptado': p.consentimientoAceptado,
          'version': p.consentimientoVersion,
        },
        'fuente': p.fuente,
      };

  static String datosComoTexto(NuevaPostulacion p) => jsonEncode(datos(p));

  static ConfirmacionPostulacion confirmacion(Map<String, dynamic> j) =>
      ConfirmacionPostulacion(
        codigo: '${j['codigo']}',
        puesto: '${j['puesto'] ?? ''}',
        empresa: '${j['empresa'] ?? ''}',
        recibidaEn: _fecha(j['recibida_en']) ?? DateTime.now(),
        email: j['email'] as String?,
      );

  static Map<String, dynamic> mapa(Object? v) {
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return Map<String, dynamic>.from(v);
    throw const FormatException('Se esperaba un objeto JSON');
  }

  static DateTime? _fecha(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
}
