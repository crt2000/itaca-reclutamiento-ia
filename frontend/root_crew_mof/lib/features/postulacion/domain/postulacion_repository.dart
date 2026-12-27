import 'oferta_publica.dart';
import 'postulacion.dart';

/// Error del portal con un mensaje para el postulante y el código HTTP (0 = sin conexión).
class PostulacionException implements Exception {
  const PostulacionException(this.mensaje, {this.codigo = 0});

  final String mensaje;
  final int codigo;

  @override
  String toString() => mensaje;
}

/// Portal público de postulación (sin login).
///
/// Implementaciones:
///  - [PostulacionApi]: API pública de Diego (S7-2), contrato en
///    docs/postulacion/CONTRATO_API_POSTULACION.md.
///  - [PostulacionEnMemoria]: datos de ejemplo.
abstract interface class PostulacionRepository {
  /// Convocatorias publicadas, más recientes primero.
  Future<List<OfertaPublica>> ofertas();

  /// Una convocatoria publicada (para el enlace directo ?convocatoria=ID).
  Future<OfertaPublica> oferta(String id);

  Future<ConfirmacionPostulacion> postular(NuevaPostulacion postulacion);
}
