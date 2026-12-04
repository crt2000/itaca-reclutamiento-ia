enum RolProceso {
  responsable('responsable', 'Responsable'),
  participa('participa', 'Participa');

  const RolProceso(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static RolProceso desdeApi(String? valor) => RolProceso.values.firstWhere(
        (r) => r.valorApi == valor,
        orElse: () => RolProceso.participa,
      );
}

/// Proceso del Manual de Procesos (MAPRO).
class Proceso {
  const Proceso({
    required this.id,
    required this.codigo,
    required this.nombre,
    this.descripcion,
  });

  final int id;
  final String codigo;
  final String nombre;
  final String? descripcion;
}

/// Proceso tal como viene dentro del detalle de un puesto.
class ProcesoVinculado {
  const ProcesoVinculado({
    required this.procesoId,
    required this.codigo,
    required this.nombre,
    required this.rol,
  });

  final int procesoId;
  final String codigo;
  final String nombre;
  final RolProceso rol;
}

/// Lo que se envía al guardar: qué proceso y con qué rol.
class VinculoProceso {
  const VinculoProceso({required this.procesoId, required this.rol});

  final int procesoId;
  final RolProceso rol;
}
