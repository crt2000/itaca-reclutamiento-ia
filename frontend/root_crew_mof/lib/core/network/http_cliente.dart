import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'api_cliente.dart';
import 'api_exception.dart';

/// Cliente HTTP común para los módulos auth_tenant, importación y auditoría.
///
/// - Agrega `Authorization: Bearer <token>` en cada petición (el token se lee
///   en el momento, así un token renovado se usa sin recrear el cliente).
/// - Agrega `X-Tenant-ID` mientras el backend no lea la empresa del JWT
///   (en producción el backend ignora este header).
/// - Convierte cualquier error en [ApiException] y avisa con [alNoAutorizado]
///   cuando el servidor responde 401 (sesión vencida o token inválido).
class HttpCliente implements ApiCliente {
  HttpCliente({
    required String baseUrl,
    String? Function()? token,
    String? tenantId,
    this.alNoAutorizado,
    Dio? dio,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl,
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 30),
              ),
            ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (opciones, siguiente) {
          final t = token?.call();
          if (t != null && t.isNotEmpty) {
            opciones.headers['Authorization'] = 'Bearer $t';
          }
          if (tenantId != null && tenantId.isNotEmpty) {
            opciones.headers['X-Tenant-ID'] = tenantId;
          }
          siguiente.next(opciones);
        },
      ),
    );
  }

  final Dio _dio;

  /// Se llama cuando una petición responde 401.
  final void Function()? alNoAutorizado;

  @override
  Future<dynamic> get(String ruta, {Map<String, dynamic>? query}) =>
      _json(() => _dio.get<dynamic>(ruta, queryParameters: _sinNulos(query)));

  @override
  Future<dynamic> post(String ruta, {Object? body}) =>
      _json(() => _dio.post<dynamic>(ruta, data: body));

  @override
  Future<dynamic> patch(String ruta, {Object? body}) =>
      _json(() => _dio.patch<dynamic>(ruta, data: body));

  @override
  Future<dynamic> put(String ruta, {Object? body}) =>
      _json(() => _dio.put<dynamic>(ruta, data: body));

  @override
  Future<void> delete(String ruta) => _json(() => _dio.delete<dynamic>(ruta));

  /// Envía un archivo como `multipart/form-data` en el campo [campo].
  @override
  Future<dynamic> subirArchivo(
    String ruta, {
    required String nombreArchivo,
    required Uint8List bytes,
    String campo = 'archivo',
  }) =>
      _json(
        () => _dio.post<dynamic>(
          ruta,
          data: FormData.fromMap({
            campo: MultipartFile.fromBytes(bytes, filename: nombreArchivo),
          }),
        ),
      );

  /// Descarga un archivo (Excel/CSV) como bytes.
  @override
  Future<Uint8List> descargar(String ruta, {Map<String, dynamic>? query}) async {
    final datos = await _json(
      () => _dio.get<List<int>>(
        ruta,
        queryParameters: _sinNulos(query),
        options: Options(responseType: ResponseType.bytes),
      ),
    );
    return Uint8List.fromList(datos as List<int>);
  }

  Future<dynamic> _json(Future<Response<dynamic>> Function() llamada) async {
    try {
      return (await llamada()).data;
    } on DioException catch (e) {
      final respuesta = e.response;
      if (respuesta == null) {
        throw ApiException(ApiException.mensajePorCodigo(0), codigo: 0);
      }
      final codigo = respuesta.statusCode ?? 0;
      if (codigo == 401) alNoAutorizado?.call();
      throw ApiException.desdeRespuesta(codigo, _cuerpoJson(respuesta.data));
    }
  }

  /// En descargas el cuerpo de error llega como bytes: se intenta leer como JSON.
  static Object? _cuerpoJson(Object? data) {
    if (data is! List<int>) return data;
    try {
      return jsonDecode(utf8.decode(data));
    } on Object {
      return null;
    }
  }

  static Map<String, dynamic>? _sinNulos(Map<String, dynamic>? query) {
    if (query == null) return null;
    return {
      for (final e in query.entries)
        if (e.value != null && '${e.value}'.isNotEmpty) e.key: e.value,
    };
  }
}
