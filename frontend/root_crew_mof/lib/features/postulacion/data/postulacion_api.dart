import 'package:dio/dio.dart';

import '../domain/oferta_publica.dart';
import '../domain/postulacion.dart';
import '../domain/postulacion_repository.dart';
import 'postulacion_json.dart';

/// Portal público contra la API de Diego (S7-2). Sin token: no hay sesión.
///
/// Usa su propio Dio porque la postulación se envía en un solo formulario
/// multipart (campo `datos` con el JSON + campo `cv` con el archivo), algo que el
/// cliente común de la app no ofrece.
class PostulacionApi implements PostulacionRepository {
  PostulacionApi(this._dio);

  factory PostulacionApi.desdeUrl(String baseUrl) => PostulacionApi(
        Dio(BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 30),
          sendTimeout: const Duration(seconds: 60),
        )),
      );

  final Dio _dio;

  @override
  Future<List<OfertaPublica>> ofertas() async {
    final r = await _llamar(() => _dio.get<dynamic>(PostulacionJson.base));
    final items = r is Map ? r['items'] : r;
    if (items is! List) return const [];
    return [for (final i in items) PostulacionJson.ofertaDesde(PostulacionJson.mapa(i))];
  }

  @override
  Future<OfertaPublica> oferta(String id) async => PostulacionJson.ofertaDesde(
        PostulacionJson.mapa(await _llamar(() => _dio.get<dynamic>(PostulacionJson.rutaOferta(id)))),
      );

  @override
  Future<ConfirmacionPostulacion> postular(NuevaPostulacion p) async {
    final formulario = FormData.fromMap({
      'datos': PostulacionJson.datosComoTexto(p),
      'cv': MultipartFile.fromBytes(
        p.cv.bytes,
        filename: p.cv.nombre,
        contentType: DioMediaType.parse(p.cv.mimeType),
      ),
    });
    final r = await _llamar(
      () => _dio.post<dynamic>(PostulacionJson.rutaPostular(p.ofertaId), data: formulario),
    );
    return PostulacionJson.confirmacion(PostulacionJson.mapa(r));
  }

  Future<dynamic> _llamar(Future<Response<dynamic>> Function() llamada) async {
    try {
      return (await llamada()).data;
    } on DioException catch (e) {
      throw _traducir(e);
    }
  }

  /// Mensajes pensados para el postulante (no para un desarrollador).
  static PostulacionException _traducir(DioException e) {
    final r = e.response;
    if (r == null) {
      return const PostulacionException(
        'No pudimos conectarnos. Revisa tu internet e inténtalo otra vez.',
      );
    }
    final codigo = r.statusCode ?? 0;
    final data = r.data;
    String? mensaje;
    if (data is Map) {
      final error = data['error'];
      if (error is Map && error['mensaje'] is String) mensaje = error['mensaje'] as String;
      if (mensaje == null && data['detail'] is String) mensaje = data['detail'] as String;
    }
    final porDefecto = switch (codigo) {
      404 => 'Esta convocatoria ya no está disponible.',
      409 => 'Ya postulaste a esta convocatoria con ese documento.',
      413 => 'El CV pesa más de 5 MB.',
      422 => 'Revisa los datos del formulario.',
      429 => 'Hiciste muchos intentos seguidos. Espera unos minutos e inténtalo otra vez.',
      _ => 'Ocurrió un problema en el servidor. Inténtalo más tarde.',
    };
    return PostulacionException(mensaje ?? porDefecto, codigo: codigo);
  }
}
