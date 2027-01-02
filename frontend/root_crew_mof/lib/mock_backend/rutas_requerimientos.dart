import '../core/network/api_exception.dart';
import '../features/auth_tenant/domain/entities/rol.dart';
import 'mock_servidor.dart';

/// Solicitudes de personal con el contrato del backend (S6-N1):
///   GET  requerimientos?estado=
///   POST requerimientos/{id}/aprobar  {comentario_gdh?}
///   POST requerimientos/{id}/observar {comentario_gdh}
class RutasRequerimientos {
  RutasRequerimientos._();

  static Future<MockRespuesta?> manejar(
    MockServidor s,
    MockPeticion p,
    List<String> seg,
    MockContexto ctx,
  ) async {
    if (seg.isEmpty || seg.first != 'requerimientos') return null;
    ctx.exigir(Modulo.solicitudes);
    switch ((p.metodo, seg)) {
      case ('GET', ['requerimientos']):
        return MockRespuesta(_listar(s, p, ctx));
      case ('POST', ['requerimientos', final id, 'aprobar']):
        return MockRespuesta(_revisar(s, id, p.cuerpo, ctx, aprobar: true));
      case ('POST', ['requerimientos', final id, 'observar']):
        return MockRespuesta(_revisar(s, id, p.cuerpo, ctx, aprobar: false));
    }
    return null;
  }

  static bool _esGdh(MockContexto ctx) => ctx.rol == Rol.analistaGdh;

  /// GDH ve las de su empresa (sin borradores); el gerente, solo las suyas.
  static bool _visible(Map<String, dynamic> r, MockContexto ctx) {
    if (r['tenant_id'] != ctx.tenantId) return false;
    if (_esGdh(ctx)) return r['estado'] != 'borrador';
    return (r['solicitante'] as Map)['id'] == ctx.usuario['id'];
  }

  static Map<String, dynamic> _salida(Map<String, dynamic> r) {
    final sol = (r['solicitante'] as Map?) ?? const {};
    return {
      for (final e in r.entries)
        if (!const {'tenant_id', 'solicitante', 'unidad_nombre'}
            .contains(e.key))
          e.key: e.value,
      'solicitante_id': sol['id'],
      'solicitante_nombre': sol['nombre'],
      'area_nombre': r['unidad_nombre'],
    };
  }

  static Map<String, dynamic> _listar(
      MockServidor s, MockPeticion p, MockContexto ctx) {
    final estado = p.q('estado');
    final lista = s.requerimientos
        .where((r) => _visible(r, ctx))
        .where((r) => estado == null || r['estado'] == estado)
        .map(_salida)
        .toList()
      // Lo más antiguo primero: se atiende por orden de llegada.
      ..sort((a, b) => '${a['created_at']}'.compareTo('${b['created_at']}'));
    return paginar(lista, p);
  }

  static Map<String, dynamic> _revisar(
    MockServidor s,
    String id,
    Map<String, dynamic> b,
    MockContexto ctx, {
    required bool aprobar,
  }) {
    if (!_esGdh(ctx)) {
      throw const ApiException('Solo GDH puede aprobar u observar solicitudes.',
          codigo: 403);
    }
    final r = s.requerimientos
        .where((x) => x['id'] == id && _visible(x, ctx))
        .firstOrNull;
    if (r == null)
      throw const ApiException('Solicitud no encontrada.', codigo: 404);
    if (r['estado'] != 'enviada') {
      throw const ApiException('Esta solicitud ya fue revisada.', codigo: 409);
    }

    final comentario = '${b['comentario_gdh'] ?? ''}'.trim();
    if (!aprobar && comentario.length < 5) {
      throw invalido(
          'Explica qué debe corregir el gerente (mínimo 5 caracteres).',
          campo: 'comentario_gdh');
    }
    if (comentario.length > 1000)
      throw invalido('Máximo 1000 caracteres.', campo: 'comentario_gdh');

    final anterior = r['estado'] as String;
    r['estado'] = aprobar ? 'aprobada' : 'observada';
    r['comentario_gdh'] = comentario.isEmpty ? null : comentario;
    r['updated_at'] = s.ahoraIso();
    s.registrarAuditoria(
      tenantId: ctx.tenantId,
      usuario: ctx.usuario,
      accion: 'editar',
      entidad: 'requerimiento',
      entidadId: id,
      entidadNombre: '${r['puesto_nombre']} (${r['cantidad']})',
      campo: 'estado',
      valorAnterior: anterior,
      valorNuevo: r['estado'] as String,
    );
    return _salida(r);
  }
}
