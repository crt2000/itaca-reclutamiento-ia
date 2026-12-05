import '../features/org_chart/domain/entities/area.dart';
import '../features/org_chart/domain/entities/pagina.dart';
import '../features/org_chart/domain/entities/proceso.dart';
import '../features/org_chart/domain/entities/puesto.dart';
import '../features/org_chart/domain/repositories/org_chart_repository.dart';
import 'mock_servidor.dart';

/// SOLO modo de ejemplo: envuelve el repositorio de puestos (Dayana) y anota
/// cada alta, edición o baja en la auditoría del mock, campo por campo.
///
/// Con la API real esto lo hace el backend (Diego, `org_mof/service.py`),
/// por eso no se usa cuando USE_MOCK=false.
class OrgChartRepositoryAuditado implements OrgChartRepository {
  OrgChartRepositoryAuditado(
    this._interno, {
    required MockServidor servidor,
    required String tenantId,
    required String usuarioId,
  })  : _s = servidor,
        _tenantId = tenantId,
        _usuarioId = usuarioId;

  final OrgChartRepository _interno;
  final MockServidor _s;
  final String _tenantId;
  final String _usuarioId;

  @override
  Future<List<Area>> listarAreas() => _interno.listarAreas();

  @override
  Future<List<Proceso>> listarProcesos() => _interno.listarProcesos();

  @override
  Future<Pagina<PuestoResumen>> listarPuestos(FiltroPuestos filtro) =>
      _interno.listarPuestos(filtro);

  @override
  Future<List<PuestoResumen>> listarTodosLosPuestos() => _interno.listarTodosLosPuestos();

  @override
  Future<PuestoDetalle> obtenerPuesto(int id) => _interno.obtenerPuesto(id);

  @override
  Future<PuestoDetalle> crearPuesto(PuestoInput datos) async {
    final nuevo = await _interno.crearPuesto(datos);
    _anotar('crear', nuevo, valorNuevo: nuevo.nombre);
    return nuevo;
  }

  @override
  Future<PuestoDetalle> actualizarPuesto(int id, PuestoInput datos) async {
    final antes = await _interno.obtenerPuesto(id);
    final despues = await _interno.actualizarPuesto(id, datos);
    final cambios = <String, (String?, String?)>{
      'nombre': (antes.nombre, despues.nombre),
      'codigo': (antes.codigo, despues.codigo),
      'area': (antes.areaNombre, despues.areaNombre),
      'reporta_a': (antes.reportaANombre, despues.reportaANombre),
      'estado': (antes.estado.etiqueta, despues.estado.etiqueta),
      'mision': (antes.mof?.mision, despues.mof?.mision),
      'funciones_principales':
          (_lista(antes.mof?.funcionesPrincipales), _lista(despues.mof?.funcionesPrincipales)),
      'responsabilidades':
          (_lista(antes.mof?.responsabilidades), _lista(despues.mof?.responsabilidades)),
      'competencias_blandas':
          (_lista(antes.mof?.competenciasBlandas), _lista(despues.mof?.competenciasBlandas)),
      'requisitos_minimos':
          (_lista(antes.mof?.requisitosMinimos), _lista(despues.mof?.requisitosMinimos)),
      'requisitos_deseables':
          (_lista(antes.mof?.requisitosDeseables), _lista(despues.mof?.requisitosDeseables)),
      'procesos_mapro': (
        _lista(antes.procesos.map((p) => p.codigo).toList()),
        _lista(despues.procesos.map((p) => p.codigo).toList()),
      ),
    };
    for (final c in cambios.entries) {
      final (anterior, nuevo) = c.value;
      if ((anterior ?? '') != (nuevo ?? '')) {
        _anotar('editar', despues, campo: c.key, valorAnterior: anterior, valorNuevo: nuevo);
      }
    }
    return despues;
  }

  @override
  Future<void> eliminarPuesto(int id) async {
    final antes = await _interno.obtenerPuesto(id);
    await _interno.eliminarPuesto(id);
    _anotar('eliminar', antes, valorAnterior: antes.nombre);
  }

  static String? _lista(List<String>? l) => l == null || l.isEmpty ? null : l.join('; ');

  void _anotar(
    String accion,
    PuestoResumen puesto, {
    String? campo,
    String? valorAnterior,
    String? valorNuevo,
  }) {
    final usuario = _s.usuarioPorId(_usuarioId);
    if (usuario == null) return;
    _s.registrarAuditoria(
      tenantId: _tenantId,
      usuario: usuario,
      accion: accion,
      entidad: 'puesto',
      entidadId: '${puesto.id}',
      entidadNombre: puesto.nombre,
      campo: campo,
      valorAnterior: valorAnterior,
      valorNuevo: valorNuevo,
    );
  }
}
