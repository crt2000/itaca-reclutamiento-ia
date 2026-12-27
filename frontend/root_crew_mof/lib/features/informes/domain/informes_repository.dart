import 'dart:typed_data';

import 'informe_candidato.dart';

/// Informe por candidato (S9-1 lo genera; S9-4 lo muestra y descarga).
///
/// Implementaciones:
///  - [InformesApi]: backend, contrato propuesto en docs/informes/CONTRATO_API_INFORMES.md.
///  - [InformesEnMemoria]: arma el informe y el PDF en la app con datos de ejemplo.
abstract interface class InformesRepository {
  Future<InformeCandidato> obtener(String candidatoId);

  /// El informe en PDF, listo para guardar o imprimir.
  Future<Uint8List> descargarPdf(String candidatoId);
}
