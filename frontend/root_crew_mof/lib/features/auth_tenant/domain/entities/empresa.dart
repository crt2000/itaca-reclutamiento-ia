enum PlanLicencia {
  basico('basico', 'Básico'),
  profesional('profesional', 'Profesional'),
  empresarial('empresarial', 'Empresarial');

  const PlanLicencia(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static PlanLicencia desdeApi(String? valor) => PlanLicencia.values.firstWhere(
        (p) => p.valorApi == valor,
        orElse: () => PlanLicencia.basico,
      );
}

enum EstadoLicencia { sinLicencia, vigente, porVencer, vencida }

class Licencia {
  const Licencia({
    required this.plan,
    required this.maxUsuarios,
    required this.inicio,
    required this.fin,
  });

  final PlanLicencia plan;
  final int maxUsuarios;
  final DateTime inicio;
  final DateTime fin;

  /// Días que faltan para el fin (negativo si ya venció).
  int diasRestantes(DateTime hoy) {
    final h = DateTime(hoy.year, hoy.month, hoy.day);
    final f = DateTime(fin.year, fin.month, fin.day);
    return f.difference(h).inDays;
  }

  EstadoLicencia estado(DateTime hoy) {
    final dias = diasRestantes(hoy);
    if (dias < 0) return EstadoLicencia.vencida;
    if (dias <= 30) return EstadoLicencia.porVencer;
    return EstadoLicencia.vigente;
  }
}

/// Administrador asignado a una empresa (resumen).
class AdministradorEmpresa {
  const AdministradorEmpresa({required this.id, required this.nombre, required this.email});

  final String id;
  final String nombre;
  final String email;
}

/// Empresa (tenant) vista por el Superadmin.
class Empresa {
  const Empresa({
    required this.id,
    required this.nombre,
    required this.ruc,
    this.activa = true,
    this.administrador,
    this.licencia,
    this.usuariosActivos = 0,
    this.creadoEn,
  });

  final String id;
  final String nombre;
  final String ruc;
  final bool activa;
  final AdministradorEmpresa? administrador;
  final Licencia? licencia;
  final int usuariosActivos;
  final DateTime? creadoEn;

  EstadoLicencia estadoLicencia(DateTime hoy) =>
      licencia?.estado(hoy) ?? EstadoLicencia.sinLicencia;
}
