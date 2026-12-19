import '../../../core/network/api_cliente.dart';
import '../../../core/utils/json_lectura.dart';
import '../domain/convocatoria.dart';
import '../domain/convocatorias_repository.dart';
import 'convocatorias_json.dart';

/// Convocatorias contra la API real (backend de Dandy, S6-N2).
class ConvocatoriasRepositoryApi implements ConvocatoriasRepository {
  ConvocatoriasRepositoryApi(this._api);

  final ApiCliente _api;

  Convocatoria _una(Object? respuesta) =>
      ConvocatoriasJson.convocatoria(JsonLectura.mapa(respuesta));

  @override
  Future<List<Convocatoria>> listar({EstadoConvocatoria? estado}) async {
    final r = JsonLectura.mapa(
      await _api.get(
        Rutas.convocatorias,
        query: {
          if (estado != null) 'estado': estado.valorApi,
          'page': 1,
          'size': 100,
        },
      ),
    );
    return JsonLectura.lista(r['items']).map(ConvocatoriasJson.convocatoria).toList();
  }

  @override
  Future<Convocatoria> editar(
    String id, {
    String? titulo,
    String? textoRedes,
    String? textoBolsa,
  }) async =>
      _una(await _api.patch(
        Rutas.convocatoria(id),
        body: ConvocatoriasJson.editar(
          titulo: titulo,
          textoRedes: textoRedes,
          textoBolsa: textoBolsa,
        ),
      ));

  @override
  Future<Convocatoria> regenerar(String id) async =>
      _una(await _api.post(Rutas.regenerarConvocatoria(id)));

  @override
  Future<Convocatoria> enviarRevision(String id) async =>
      _una(await _api.post(Rutas.enviarRevisionConvocatoria(id)));

  @override
  Future<Convocatoria> devolver(String id, {required String comentario}) async =>
      _una(await _api.post(
        Rutas.devolverConvocatoria(id),
        body: ConvocatoriasJson.devolver(comentario),
      ));

  @override
  Future<Convocatoria> publicar(String id, {bool perfilRevisado = false}) async =>
      _una(await _api.post(
        Rutas.publicarConvocatoria(id),
        body: ConvocatoriasJson.publicar(perfilRevisado: perfilRevisado),
      ));
}
