import 'dart:typed_data';

import '../../../core/network/api_cliente.dart';
import '../../candidatos/data/candidatos_json.dart';
import '../domain/informe_candidato.dart';
import '../domain/informes_repository.dart';
import 'informes_json.dart';

/// Informe contra el backend (S9-1): el JSON para la pantalla y el PDF que
/// genera el servidor, con el cliente HTTP común (token de la sesión).
class InformesApi implements InformesRepository {
  InformesApi(this._api);

  final ApiCliente _api;

  @override
  Future<InformeCandidato> obtener(String candidatoId) async => InformesJson.informeDesde(
        CandidatosJson.mapa(await _api.get(InformesJson.informe(candidatoId))),
      );

  @override
  Future<Uint8List> descargarPdf(String candidatoId) => _api.descargar(InformesJson.pdf(candidatoId));
}
