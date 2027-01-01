import 'dart:typed_data';

import 'candidato.dart';

/// Candidatos de las convocatorias de la empresa de la sesión (solo GDH).
///
/// Implementaciones:
///  - [CandidatosApi]: backend (S7-2 postulaciones, S8-1 CV, S8-2 puntaje).
///    Contrato propuesto en docs/candidatos/CONTRATO_API_CANDIDATOS.md.
///  - [CandidatosEnMemoria]: datos de ejemplo.
abstract interface class CandidatosRepository {
  /// Candidatos de una convocatoria, de mayor a menor puntaje.
  Future<List<CandidatoResumen>> listar(String convocatoriaId);

  Future<Candidato> obtener(String id);

  /// El archivo original del CV, tal como lo subió el postulante.
  Future<Uint8List> descargarCv(String id);
}
