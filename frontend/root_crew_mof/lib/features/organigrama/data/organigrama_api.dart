import '../../../core/network/api_cliente.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/json_lectura.dart';

/// Estado de validación de una unidad de negocio
/// (`GET /org/organigrama/estado` y respuesta de `POST /org/organigrama/validar`).
class EstadoUnidad {
  const EstadoUnidad({
    required this.unidadId,
    required this.validado,
    required this.revision,
    this.validadoPor,
    this.validadoEn,
  });

  final int unidadId;
  final bool validado;

  /// Número de revisión: se envía al validar; si cambió, la API responde 409.
  final int revision;
  final String? validadoPor;
  final DateTime? validadoEn;

  factory EstadoUnidad.desdeJson(Map<String, dynamic> j) => EstadoUnidad(
        unidadId: JsonLectura.entero(j['unidad_id']),
        validado: j['estado'] == 'validado',
        revision: JsonLectura.entero(j['revision'], porDefecto: 1),
        validadoPor: JsonLectura.textoONulo(j['validado_por']),
        validadoEn: JsonLectura.fecha(j['validado_en']),
      );
}

/// Llamadas del organigrama al backend: estado/validación por unidad (Diego)
/// y guardado de áreas y puestos (Dandy). Los errores salen como [ApiException].
class OrganigramaApi {
  OrganigramaApi(this._api);

  final ApiCliente _api;

  Future<EstadoUnidad> estado(int unidadId) async => EstadoUnidad.desdeJson(
        JsonLectura.mapa(
          await _api.get(Rutas.organigramaEstado, query: {'unidad_id': unidadId}),
        ),
      );

  Future<EstadoUnidad> validar(int unidadId, int revision) async =>
      EstadoUnidad.desdeJson(
        JsonLectura.mapa(
          await _api.post(
            Rutas.organigramaValidar,
            body: {'unidad_id': unidadId, 'revision': revision},
          ),
        ),
      );

  /// Crea un área y devuelve su id.
  Future<int> crearArea({required String nombre, required String tipo, int? padreId}) async {
    final r = await _api.post(
      Rutas.areas,
      body: {'nombre': nombre, 'tipo': tipo, 'area_padre_id': padreId},
    );
    return JsonLectura.entero(JsonLectura.mapa(r)['id']);
  }

  Future<void> actualizarArea(int id, Map<String, Object?> cambios) =>
      _api.patch(Rutas.area(id), body: cambios);

  Future<void> eliminarArea(int id) => _api.delete(Rutas.area(id));

  /// Crea un puesto (sin ficha MOF) y devuelve su id.
  Future<int> crearPuesto({
    required String nombre,
    required int areaId,
    int? reportaAId,
  }) async {
    final r = await _api.post(
      Rutas.puestos,
      body: {'nombre': nombre, 'area_id': areaId, 'reporta_a_puesto_id': reportaAId},
    );
    return JsonLectura.entero(JsonLectura.mapa(r)['id']);
  }

  Future<void> actualizarPuesto(int id, Map<String, Object?> cambios) =>
      _api.patch(Rutas.puesto(id), body: cambios);

  Future<void> eliminarPuesto(int id) => _api.delete(Rutas.puesto(id));
}
