import '../../../core/network/api_cliente.dart';
import '../domain/solicitud_personal.dart';
import '../domain/solicitudes_repository.dart';
import 'solicitudes_json.dart';

/// Solicitudes contra el backend (S6-N1, Diego), con el cliente HTTP común
/// (token de la sesión, 401 → cierre de sesión, errores como ApiException).
class SolicitudesRepositoryApi implements SolicitudesRepository {
  SolicitudesRepositoryApi(this._api);

  final ApiCliente _api;

  @override
  Future<List<SolicitudPersonal>> listarMias() async {
    final r = await _api.get(SolicitudesJson.base, query: {'mias': true, 'size': 100});
    final items = r is Map ? r['items'] : r;
    if (items is! List) return const [];
    return [for (final i in items) SolicitudesJson.solicitud(SolicitudesJson.mapa(i))];
  }

  @override
  Future<SolicitudPersonal> enviar(NuevaSolicitud datos) async {
    // 1) Se crea en borrador. 2) Se envía a GDH.
    final creada = SolicitudesJson.solicitud(
      SolicitudesJson.mapa(await _api.post(SolicitudesJson.base, body: SolicitudesJson.crear(datos))),
    );
    final enviada = await _api.post(SolicitudesJson.enviar(creada.id));
    return SolicitudesJson.solicitud(SolicitudesJson.mapa(enviada));
  }
}
