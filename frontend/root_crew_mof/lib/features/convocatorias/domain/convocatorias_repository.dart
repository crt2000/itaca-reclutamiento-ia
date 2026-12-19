import 'convocatoria.dart';

/// Convocatorias (S6-N2). Implementaciones: API real y datos de ejemplo en memoria.
///
/// Los errores llegan como `ApiException` (403 sin permiso, 404 no existe o es de otra
/// empresa, 409 estado inválido o perfil sin revisar, 422 datos inválidos).
abstract interface class ConvocatoriasRepository {
  Future<List<Convocatoria>> listar({EstadoConvocatoria? estado});

  /// Cambia solo los campos que se indican (borrador o en revisión).
  Future<Convocatoria> editar(
    String id, {
    String? titulo,
    String? textoRedes,
    String? textoBolsa,
  });

  /// Vuelve a generar los textos (solo borrador).
  Future<Convocatoria> regenerar(String id);

  Future<Convocatoria> enviarRevision(String id);

  /// Devuelve a borrador. El comentario es obligatorio.
  Future<Convocatoria> devolver(String id, {required String comentario});

  /// [perfilRevisado] debe ser true si el perfil cambió desde la solicitud.
  Future<Convocatoria> publicar(String id, {bool perfilRevisado = false});
}

/// Límites de los textos (los mismos que valida el backend).
class LimitesConvocatoria {
  LimitesConvocatoria._();

  static const tituloMin = 5;
  static const tituloMax = 200;
  static const redesMin = 20;
  static const redesMax = 3000;
  static const bolsaMin = 50;
  static const bolsaMax = 10000;
}
