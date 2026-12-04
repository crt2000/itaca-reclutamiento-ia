import '../entities/area.dart';
import '../entities/pagina.dart';
import '../entities/proceso.dart';
import '../entities/puesto.dart';

/// Lo que las pantallas necesitan del módulo org_chart.
/// La implementación (datos de ejemplo o API real) se elige en org_chart_module.dart.
abstract interface class OrgChartRepository {
  Future<List<Area>> listarAreas();

  Future<List<Proceso>> listarProcesos();

  Future<Pagina<PuestoResumen>> listarPuestos(FiltroPuestos filtro);

  /// Todos los puestos de la empresa (para el desplegable "Reporta a").
  Future<List<PuestoResumen>> listarTodosLosPuestos();

  Future<PuestoDetalle> obtenerPuesto(int id);

  Future<PuestoDetalle> crearPuesto(PuestoInput datos);

  Future<PuestoDetalle> actualizarPuesto(int id, PuestoInput datos);

  Future<void> eliminarPuesto(int id);
}
