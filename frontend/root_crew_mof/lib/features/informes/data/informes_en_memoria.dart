import 'dart:typed_data';

import '../../../core/network/api_exception.dart';
import '../../candidatos/domain/candidatos_repository.dart';
import '../domain/armar_informe.dart';
import '../domain/informe_candidato.dart';
import '../domain/informes_repository.dart';
import 'pdf_informe.dart';

/// Informe con datos de ejemplo: lo arma en la app con la misma regla que se
/// propone a S9-1 ([ArmadorInforme]) a partir de los candidatos de ejemplo, y
/// genera el PDF localmente ([PdfInforme]).
class InformesEnMemoria implements InformesRepository {
  InformesEnMemoria(this._candidatos, {DateTime Function()? reloj}) : _reloj = reloj ?? DateTime.now;

  final CandidatosRepository _candidatos;
  final DateTime Function() _reloj;

  @override
  Future<InformeCandidato> obtener(String candidatoId) async {
    final c = await _candidatos.obtener(candidatoId);
    final informe = ArmadorInforme.desde(c, ahora: _reloj());
    if (informe == null) {
      throw const ApiException(
        'El informe estará listo cuando termine la evaluación del CV.',
        codigo: 409,
      );
    }
    return informe;
  }

  @override
  Future<Uint8List> descargarPdf(String candidatoId) async =>
      PdfInforme.generar(await obtener(candidatoId));
}
