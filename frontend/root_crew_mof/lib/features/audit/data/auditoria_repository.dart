import '../../../core/network/api_cliente.dart';
import '../../../core/utils/json_lectura.dart';
import '../../org_chart/domain/entities/pagina.dart';
import '../domain/registro_auditoria.dart';

/// Historial de cambios del organigrama.
/// GET /api/v1/org/auditoria (contrato propuesto a Diego: docs/auth_tenant/CONTRATO_API_FRONT.md).
class AuditoriaRepository {
  AuditoriaRepository(this._api);

  final ApiCliente _api;

  Future<Pagina<RegistroAuditoria>> listar(
    FiltroAuditoria filtro, {
    int pagina = 1,
    int tamano = 25,
  }) async {
    final r = JsonLectura.mapa(
      await _api.get(
        Rutas.auditoria,
        query: {
          'usuario': filtro.usuario?.trim(),
          'entidad': filtro.entidad?.valorApi,
          'accion': filtro.accion?.valorApi,
          'desde': filtro.desde == null ? null : JsonLectura.soloFecha(filtro.desde!),
          'hasta': filtro.hasta == null ? null : JsonLectura.soloFecha(filtro.hasta!),
          'page': pagina,
          'size': tamano,
        },
      ),
    );
    return Pagina(
      items: JsonLectura.lista(r['items']).map(registro).toList(),
      total: JsonLectura.entero(r['total']),
      pagina: JsonLectura.entero(r['page'], porDefecto: pagina),
      tamano: JsonLectura.entero(r['size'], porDefecto: tamano),
      paginas: JsonLectura.entero(r['pages']),
    );
  }

  static RegistroAuditoria registro(Map<String, dynamic> j) {
    final u = JsonLectura.mapa(j['usuario']);
    return RegistroAuditoria(
      id: JsonLectura.texto(j['id']),
      fecha: JsonLectura.fecha(j['fecha']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      usuarioId: JsonLectura.textoONulo(u['id']),
      usuarioNombre: JsonLectura.textoONulo(u['nombre']) ?? 'Sistema',
      accion: AccionAuditoria.desdeApi(j['accion'] as String?),
      entidad: EntidadAuditoria.desdeApi(j['entidad'] as String?),
      entidadId: JsonLectura.textoONulo(j['entidad_id']),
      entidadNombre: JsonLectura.texto(j['entidad_nombre']),
      campo: JsonLectura.textoONulo(j['campo']),
      valorAnterior: JsonLectura.textoONulo(j['valor_anterior']),
      valorNuevo: JsonLectura.textoONulo(j['valor_nuevo']),
    );
  }
}
