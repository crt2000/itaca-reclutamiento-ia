import '../core/network/api_exception.dart';
import '../features/auth_tenant/domain/entities/rol.dart';
import 'mock_servidor.dart';

/// Importación y exportación del organigrama (contrato de Dandy, ya implementado).
///
/// El mock NO lee el Excel: devuelve las respuestas reales que dio el backend
/// de Dandy con los archivos de `entregas/`:
///  - si el nombre del archivo contiene "error" -> vista previa con 9 errores;
///  - cualquier otro .xlsx/.csv -> vista previa válida de 34 filas.
/// Para validar un archivo propio, usar la API real (USE_MOCK=false).
class RutasImportacion {
  RutasImportacion._();

  static const _maxBytes = 5 * 1024 * 1024;

  static Future<MockRespuesta?> manejar(
    MockServidor s,
    MockPeticion p,
    List<String> seg,
    MockContexto ctx,
  ) async {
    switch ((p.metodo, seg)) {
      case ('GET', ['org', 'importacion', 'plantilla']):
        ctx.exigir(Modulo.importacion);
        return MockRespuesta(await s.archivo('plantilla_organigrama.${_formato(p)}'));
      case ('GET', ['org', 'exportacion']):
        ctx.exigir(Modulo.importacion);
        return MockRespuesta(await s.archivo('organigrama_ejemplo.${_formato(p)}'));
      case ('POST', ['org', 'importacion', 'vista-previa']):
        ctx.exigir(Modulo.importacion);
        return MockRespuesta(_vistaPrevia(s, p, ctx));
      case ('GET', ['org', 'importacion', final id]):
        ctx.exigir(Modulo.importacion);
        return MockRespuesta(_salida(_lote(s, id, ctx)));
      case ('POST', ['org', 'importacion', final id, 'confirmar']):
        ctx.exigir(Modulo.importacion);
        return MockRespuesta(_confirmar(s, id, ctx));
    }
    return null;
  }

  static String _formato(MockPeticion p) {
    final f = p.q('formato') ?? 'xlsx';
    if (f != 'xlsx' && f != 'csv') throw invalido('Formato inválido: use xlsx o csv.', campo: 'formato');
    return f;
  }

  static Map<String, dynamic> _vistaPrevia(MockServidor s, MockPeticion p, MockContexto ctx) {
    final nombre = p.archivoNombre ?? 'archivo';
    final bytes = p.archivoBytes;
    final punto = nombre.lastIndexOf('.');
    final ext = punto < 0 ? '' : nombre.substring(punto + 1).toLowerCase();
    // Mismos mensajes que el backend de Dandy.
    if (ext != 'xlsx' && ext != 'csv') {
      throw const ApiException('Formato no soportado: use .xlsx o .csv', codigo: 422);
    }
    if (bytes == null || bytes.isEmpty) {
      throw const ApiException('El archivo está vacío', codigo: 422);
    }
    if (bytes.length > _maxBytes) {
      throw const ApiException('El archivo supera el máximo de 5 MB', codigo: 422);
    }
    final modelo = nombre.toLowerCase().contains('error') ? 'con_errores' : 'valido';
    final lote = MockServidor.copia(s.lotesModelo[modelo] as Map)
      ..['id'] = s.uuid()
      ..['archivo_nombre'] = nombre
      ..['formato'] = ext
      ..['estado'] = 'vista_previa'
      ..['created_at'] = s.ahoraIso()
      ..['confirmado_at'] = null
      ..['tenant_id'] = ctx.tenantId;
    s.lotes[lote['id'] as String] = lote;
    return _salida(lote);
  }

  static Map<String, dynamic> _lote(MockServidor s, String id, MockContexto ctx) {
    final lote = s.lotes[id];
    if (lote == null || lote['tenant_id'] != ctx.tenantId) {
      throw const ApiException('Lote de importación no encontrado', codigo: 404);
    }
    return lote;
  }

  static Map<String, dynamic> _confirmar(MockServidor s, String id, MockContexto ctx) {
    final lote = _lote(s, id, ctx);
    if (lote['estado'] == 'confirmado') {
      throw const ApiException('El lote ya fue confirmado', codigo: 409);
    }
    final errores = lote['errores'] as List;
    if (errores.isNotEmpty) {
      throw ApiException(
        'La carga tiene ${errores.length} error(es). No se guardó nada: '
        'corrija el archivo y vuelva a subirlo',
        codigo: 422,
        detalles: errores,
      );
    }
    lote['estado'] = 'confirmado';
    lote['confirmado_at'] = s.ahoraIso();
    final resumen = lote['resumen'] as Map;
    s.registrarAuditoria(
      tenantId: ctx.tenantId,
      usuario: ctx.usuario,
      accion: 'importar',
      entidad: 'organigrama',
      entidadId: id,
      entidadNombre: '${lote['archivo_nombre']}',
      valorNuevo: '${resumen['puestos_a_crear'] ?? 0} puestos creados, '
          '${resumen['puestos_a_actualizar'] ?? 0} actualizados',
    );
    return _salida(lote);
  }

  static Map<String, dynamic> _salida(Map<String, dynamic> lote) => {
        for (final e in lote.entries)
          if (e.key != 'tenant_id') e.key: e.value,
      };
}
