import '../../../core/network/api_cliente.dart';
import '../../../core/utils/json_lectura.dart';
import '../../org_chart/domain/entities/pagina.dart';
import '../domain/solicitud.dart';

/// Solicitudes de personal (requerimientos).
///
/// Contrato propuesto para el backend de reclutamiento:
///   GET  /api/v1/requerimientos?estado=&page=&size=  → página de solicitudes
///        (GDH ve las de su empresa menos los borradores; el gerente, las suyas)
///   POST /api/v1/requerimientos/{id}/aprobar  {comentario?}
///   POST /api/v1/requerimientos/{id}/observar {comentario}  (obligatorio)
/// Solo se aprueba u observa una solicitud enviada (409 si ya se revisó).
class SolicitudesRepository {
  SolicitudesRepository(this._api);

  final ApiCliente _api;

  Future<Pagina<Solicitud>> listar({
    EstadoSolicitud? estado,
    int pagina = 1,
    int tamano = 50,
  }) async {
    final r = JsonLectura.mapa(
      await _api.get(
        Rutas.requerimientos,
        query: {'estado': estado?.valorApi, 'page': pagina, 'size': tamano},
      ),
    );
    return Pagina(
      items: JsonLectura.lista(r['items']).map(solicitud).toList(),
      total: JsonLectura.entero(r['total']),
      pagina: JsonLectura.entero(r['page'], porDefecto: pagina),
      tamano: JsonLectura.entero(r['size'], porDefecto: tamano),
      paginas: JsonLectura.entero(r['pages']),
    );
  }

  Future<Solicitud> aprobar(String id, {String? comentario}) async {
    final texto = comentario?.trim();
    final r = await _api.post(
      Rutas.aprobarRequerimiento(id),
      body: {if (texto != null && texto.isNotEmpty) 'comentario': texto},
    );
    return solicitud(JsonLectura.mapa(r));
  }

  Future<Solicitud> observar(String id, {required String comentario}) async {
    final r = await _api.post(Rutas.observarRequerimiento(id),
        body: {'comentario': comentario.trim()});
    return solicitud(JsonLectura.mapa(r));
  }

  static Solicitud solicitud(Map<String, dynamic> j) {
    final s = JsonLectura.mapa(j['solicitante']);
    return Solicitud(
      id: JsonLectura.texto(j['id']),
      puestoId: JsonLectura.entero(j['puesto_id']),
      puestoNombre: JsonLectura.texto(j['puesto_nombre']),
      unidadNombre: JsonLectura.textoONulo(j['unidad_nombre']),
      solicitanteId: JsonLectura.textoONulo(s['id']),
      solicitanteNombre: JsonLectura.textoONulo(s['nombre']) ?? '—',
      motivo: JsonLectura.texto(j['motivo']),
      cantidad: JsonLectura.entero(j['cantidad'], porDefecto: 1),
      fechaRequerida: JsonLectura.fecha(j['fecha_requerida']),
      perfilVersion:
          j['perfil_version'] is int ? j['perfil_version'] as int : null,
      estado: EstadoSolicitud.desdeApi(j['estado'] as String?),
      comentarioGdh: JsonLectura.textoONulo(j['comentario_gdh']),
      creada: JsonLectura.fecha(j['created_at']),
      actualizada: JsonLectura.fecha(j['updated_at']),
    );
  }
}
