import '../../domain/entities/area.dart';
import '../../domain/entities/pagina.dart';
import '../../domain/entities/proceso.dart';
import '../../domain/entities/puesto.dart';
import '../../domain/repositories/org_chart_repository.dart';
import '../api/org_api_client.dart';
import '../mappers/org_json.dart';

class OrgChartRepositoryImpl implements OrgChartRepository {
  OrgChartRepositoryImpl(this._api);

  final OrgApiClient _api;

  @override
  Future<List<Area>> listarAreas() => _todas(OrgRutas.areas, OrgJson.area);

  @override
  Future<List<Proceso>> listarProcesos() =>
      _todas(OrgRutas.procesos, OrgJson.proceso);

  @override
  Future<List<PuestoResumen>> listarTodosLosPuestos() =>
      _todas(OrgRutas.puestos, OrgJson.puestoResumen);

  @override
  Future<Pagina<PuestoResumen>> listarPuestos(FiltroPuestos f) async {
    final texto = f.texto?.trim();
    final respuesta = await _api.get(
      OrgRutas.puestos,
      query: {
        if (texto != null && texto.isNotEmpty) 'q': texto,
        if (f.areaId != null) 'area_id': f.areaId,
        if (f.areaId != null) 'incluir_subareas': f.incluirSubareas,
        if (f.estado != null) 'estado': f.estado!.valorApi,
        'page': f.pagina,
        'size': f.tamano,
      },
    );
    return OrgJson.pagina(OrgJson.mapa(respuesta), OrgJson.puestoResumen);
  }

  @override
  Future<PuestoDetalle> obtenerPuesto(int id) async =>
      OrgJson.puestoDetalle(OrgJson.mapa(await _api.get(OrgRutas.puesto(id))));

  @override
  Future<PuestoDetalle> crearPuesto(PuestoInput datos) async {
    final r = await _api.post(OrgRutas.puestos, body: OrgJson.puestoACrear(datos));
    return OrgJson.puestoDetalle(OrgJson.mapa(r));
  }

  @override
  Future<PuestoDetalle> actualizarPuesto(int id, PuestoInput datos) async {
    final r = await _api.patch(
      OrgRutas.puesto(id),
      body: OrgJson.puestoAActualizar(datos),
    );
    return OrgJson.puestoDetalle(OrgJson.mapa(r));
  }

  @override
  Future<void> eliminarPuesto(int id) => _api.delete(OrgRutas.puesto(id));

  /// Recorre todas las páginas (size máx. 100 según el OpenAPI).
  Future<List<T>> _todas<T>(
    String ruta,
    T Function(Map<String, dynamic>) convertir,
  ) async {
    final resultado = <T>[];
    var pagina = 1;
    while (true) {
      final r = await _api.get(ruta, query: {'page': pagina, 'size': 100});
      final p = OrgJson.pagina(OrgJson.mapa(r), convertir);
      resultado.addAll(p.items);
      if (!p.hayMas || pagina >= 50) break;
      pagina++;
    }
    return resultado;
  }
}
