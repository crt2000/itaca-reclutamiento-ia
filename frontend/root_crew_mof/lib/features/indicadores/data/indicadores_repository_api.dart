import '../../../core/network/api_cliente.dart';
import '../../../core/network/api_exception.dart';
import '../domain/indicadores.dart';
import '../domain/indicadores_repository.dart';
import 'indicadores_json.dart';

/// Implementación HTTP sobre `GET /api/v1/indicadores` (S9-2 de Dandy).
class IndicadoresRepositoryApi implements IndicadoresRepository {
  IndicadoresRepositoryApi(this._cliente);

  final ApiCliente _cliente;

  @override
  Future<TableroIndicadores> obtener({
    FiltroIndicadores filtro = const FiltroIndicadores(),
  }) async {
    try {
      final query = <String, dynamic>{
        if (filtro.convocatoriaId != null && filtro.convocatoriaId!.isNotEmpty)
          'convocatoria_id': filtro.convocatoriaId,
        if (filtro.desde != null) 'desde': _fechaIso(filtro.desde!),
        if (filtro.hasta != null) 'hasta': _fechaIso(filtro.hasta!),
      };
      final raw = await _cliente.get(
        Rutas.indicadores,
        query: query.isEmpty ? null : query,
      );
      final mapa = raw is Map<String, dynamic>
          ? raw
          : Map<String, dynamic>.from(raw as Map);
      return IndicadoresJson.tablero(mapa);
    } on ApiException catch (e) {
      throw IndicadoresException(e.mensaje, codigo: e.codigo);
    }
  }

  static String _fechaIso(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }
}
