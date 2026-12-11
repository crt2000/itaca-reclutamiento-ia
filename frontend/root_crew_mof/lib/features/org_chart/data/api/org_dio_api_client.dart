import 'package:dio/dio.dart';

import '../../../../core/config/app_config.dart';
import '../../domain/errors/org_exception.dart';
import 'org_api_client.dart';

/// Cliente real contra el backend de org_mof.
class OrgDioApiClient implements OrgApiClient {
  OrgDioApiClient(this._dio);

  factory OrgDioApiClient.desdeConfig(AppConfig config) {
    final dio = Dio(
      BaseOptions(
        baseUrl: config.apiBaseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 20),
        headers: {
          // Mientras no esté el login de Diego, el backend acepta X-Tenant-ID.
          if (config.tenantId.isNotEmpty) 'X-Tenant-ID': config.tenantId,
          if (config.token != null) 'Authorization': 'Bearer ${config.token}',
        },
      ),
    );
    return OrgDioApiClient(dio);
  }

  final Dio _dio;

  @override
  Future<dynamic> get(String ruta, {Map<String, dynamic>? query}) => _ejecutar(
        () => _dio.get<dynamic>(ruta, queryParameters: _sinNulos(query)),
      );

  @override
  Future<dynamic> post(String ruta, {Object? body}) =>
      _ejecutar(() => _dio.post<dynamic>(ruta, data: body));

  @override
  Future<dynamic> patch(String ruta, {Object? body}) =>
      _ejecutar(() => _dio.patch<dynamic>(ruta, data: body));

  @override
  Future<dynamic> put(String ruta, {Object? body}) =>
      _ejecutar(() => _dio.put<dynamic>(ruta, data: body));

  @override
  Future<void> delete(String ruta) async {
    await _ejecutar(() => _dio.delete<dynamic>(ruta));
  }

  Future<dynamic> _ejecutar(Future<Response<dynamic>> Function() llamada) async {
    try {
      final respuesta = await llamada();
      return respuesta.data;
    } on DioException catch (e) {
      throw _traducir(e);
    }
  }

  static Map<String, dynamic>? _sinNulos(Map<String, dynamic>? query) {
    if (query == null) return null;
    return {
      for (final e in query.entries)
        if (e.value != null) e.key: e.value,
    };
  }

  static OrgException _traducir(DioException e) {
    final respuesta = e.response;
    if (respuesta == null) {
      return OrgException(
        'No se pudo conectar con el servidor (${e.requestOptions.baseUrl}). '
        '¿Está corriendo el backend?',
      );
    }
    final codigo = respuesta.statusCode ?? 0;
    final detalle = _detalle(respuesta.data);
    final porDefecto = switch (codigo) {
      404 => 'No existe (o pertenece a otra empresa).',
      409 => 'Conflicto: código duplicado o registro con dependencias.',
      422 => 'Datos inválidos o regla de negocio incumplida.',
      401 || 403 => 'No tienes permiso para esta acción.',
      _ => 'Error del servidor ($codigo).',
    };
    return OrgException(detalle ?? porDefecto, codigo: codigo);
  }

  /// Formato actual del backend: {"error": {"mensaje": "texto", ...}}.
  /// Formato FastAPI: {"detail": "texto"} o {"detail": [{"msg": ...}, ...]}.
  static String? _detalle(Object? data) {
    if (data is! Map) return null;
    final error = data['error'];
    if (error is Map) {
      final mensaje = error['mensaje'];
      if (mensaje is String && mensaje.isNotEmpty) return mensaje;
    }
    final detail = data['detail'];
    if (detail is String && detail.isNotEmpty) return detail;
    if (detail is List && detail.isNotEmpty) {
      return detail
          .map((d) => d is Map ? '${d['msg'] ?? d}' : '$d')
          .join('\n');
    }
    return null;
  }
}
