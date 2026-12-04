import 'ficha_mof.dart';
import 'proceso.dart';

enum EstadoPuesto {
  activo('activo', 'Activo'),
  inactivo('inactivo', 'Inactivo');

  const EstadoPuesto(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static EstadoPuesto desdeApi(String? valor) =>
      valor == 'inactivo' ? EstadoPuesto.inactivo : EstadoPuesto.activo;
}

/// Puesto en un listado (PuestoResumen del OpenAPI).
class PuestoResumen {
  const PuestoResumen({
    required this.id,
    required this.codigo,
    required this.nombre,
    required this.areaId,
    required this.areaNombre,
    required this.estado,
    required this.tieneMof,
    this.reportaAPuestoId,
    this.reportaANombre,
    this.creadoEn,
    this.actualizadoEn,
  });

  final int id;
  final String codigo;
  final String nombre;
  final int areaId;
  final String areaNombre;
  final EstadoPuesto estado;
  final bool tieneMof;
  final int? reportaAPuestoId;
  final String? reportaANombre;
  final DateTime? creadoEn;
  final DateTime? actualizadoEn;
}

/// Puesto completo con su ficha MOF y procesos (PuestoDetalle del OpenAPI).
class PuestoDetalle extends PuestoResumen {
  const PuestoDetalle({
    required super.id,
    required super.codigo,
    required super.nombre,
    required super.areaId,
    required super.areaNombre,
    required super.estado,
    required super.tieneMof,
    super.reportaAPuestoId,
    super.reportaANombre,
    super.creadoEn,
    super.actualizadoEn,
    this.mof,
    this.procesos = const [],
  });

  final FichaMof? mof;
  final List<ProcesoVinculado> procesos;

  /// Porcentaje (0 a 1) de secciones llenas: las 6 del MOF + procesos MAPRO.
  double get completitud {
    final secciones = (mof?.seccionesCompletas ?? 0) + (procesos.isEmpty ? 0 : 1);
    return secciones / (FichaMof.totalSecciones + 1);
  }
}

/// Datos que el formulario envía para crear o editar un puesto.
class PuestoInput {
  const PuestoInput({
    required this.nombre,
    required this.areaId,
    this.codigo,
    this.reportaAPuestoId,
    this.estado = EstadoPuesto.activo,
    this.mof = const FichaMof(),
    this.procesos = const [],
  });

  final String nombre;
  final int? areaId;
  final String? codigo;
  final int? reportaAPuestoId;
  final EstadoPuesto estado;
  final FichaMof mof;
  final List<VinculoProceso> procesos;
}

/// Filtros del listado (query params de GET /api/v1/org/puestos).
class FiltroPuestos {
  const FiltroPuestos({
    this.texto,
    this.areaId,
    this.incluirSubareas = true,
    this.estado,
    this.pagina = 1,
    this.tamano = 20,
  });

  final String? texto;
  final int? areaId;
  final bool incluirSubareas;
  final EstadoPuesto? estado;
  final int pagina;
  final int tamano;
}
