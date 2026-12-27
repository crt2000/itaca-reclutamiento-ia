import '../features/auth_tenant/domain/entities/rol.dart';
import 'mock_servidor.dart';

/// GET /api/v1/org/auditoria (contrato propuesto a Diego).
/// Filtros: usuario (texto), entidad, accion, desde, hasta (YYYY-MM-DD), page, size.
class RutasAuditoria {
  RutasAuditoria._();

  static Future<MockRespuesta?> manejar(
    MockServidor s,
    MockPeticion p,
    List<String> seg,
    MockContexto ctx,
  ) async {
    if (p.metodo != 'GET' || seg.length != 2 || seg[0] != 'org' || seg[1] != 'auditoria') {
      return null;
    }
    ctx.exigir(Modulo.auditoria);

    final usuario = p.q('usuario')?.toLowerCase();
    final entidad = p.q('entidad');
    final accion = p.q('accion');
    final desde = DateTime.tryParse(p.q('desde') ?? '');
    final hastaDia = DateTime.tryParse(p.q('hasta') ?? '');
    // "hasta" incluye todo ese día (hora local de quien consulta).
    final hasta = hastaDia?.add(const Duration(days: 1));

    final lista = s.auditoria
        .where((a) => a['tenant_id'] == ctx.tenantId)
        .where((a) => entidad == null || a['entidad'] == entidad)
        .where((a) => accion == null || a['accion'] == accion)
        .where((a) =>
            usuario == null ||
            '${(a['usuario'] as Map)['nombre']}'.toLowerCase().contains(usuario))
        .where((a) {
          final f = DateTime.parse(a['fecha'] as String).toLocal();
          return (desde == null || !f.isBefore(desde)) && (hasta == null || f.isBefore(hasta));
        })
        .map((a) => {
              for (final e in a.entries)
                if (e.key != 'tenant_id') e.key: e.value,
            })
        .toList()
      ..sort((a, b) => DateTime.parse('${b['fecha']}').compareTo(DateTime.parse('${a['fecha']}')));
    return MockRespuesta(paginar(lista, p));
  }
}
