import 'dart:typed_data';

import '../../../core/network/api_cliente.dart';
import '../domain/candidato.dart';
import '../domain/candidatos_repository.dart';
import 'candidatos_json.dart';

/// Candidatos contra el backend, con el cliente HTTP común (token de la sesión,
/// 401 → cierre de sesión, errores como ApiException con su mensaje).
class CandidatosApi implements CandidatosRepository {
  CandidatosApi(this._api);

  final ApiCliente _api;

  @override
  Future<List<CandidatoResumen>> listar(String convocatoriaId) async {
    final r = await _api.get(
      CandidatosJson.deConvocatoria(convocatoriaId),
      query: {'orden': 'puntaje', 'size': 100},
    );
    final items = r is Map ? r['items'] : r;
    if (items is! List) return const [];
    return [for (final i in items) CandidatosJson.resumen(CandidatosJson.mapa(i))];
  }

  @override
  Future<Candidato> obtener(String id) async =>
      CandidatosJson.candidatoDesde(CandidatosJson.mapa(await _api.get(CandidatosJson.candidato(id))));

  @override
  Future<Uint8List> descargarCv(String id) => _api.descargar(CandidatosJson.cv(id));
}
