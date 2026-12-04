/// Ficha del Manual de Organización y Funciones (MOF) de un puesto.
/// Campos según MOFIn / MOFOut del OpenAPI de Dandy.
class FichaMof {
  const FichaMof({
    this.mision,
    this.funcionesPrincipales = const [],
    this.responsabilidades = const [],
    this.competenciasBlandas = const [],
    this.requisitosMinimos = const [],
    this.requisitosDeseables = const [],
    this.version,
    this.actualizadoEn,
  });

  final String? mision;
  final List<String> funcionesPrincipales;
  final List<String> responsabilidades;
  final List<String> competenciasBlandas;
  final List<String> requisitosMinimos;
  final List<String> requisitosDeseables;

  /// Solo lectura: lo pone el backend al guardar.
  final int? version;
  final DateTime? actualizadoEn;

  static const int totalSecciones = 6;

  bool get tieneMision => mision != null && mision!.trim().isNotEmpty;

  int get seccionesCompletas => [
        tieneMision,
        funcionesPrincipales.isNotEmpty,
        responsabilidades.isNotEmpty,
        competenciasBlandas.isNotEmpty,
        requisitosMinimos.isNotEmpty,
        requisitosDeseables.isNotEmpty,
      ].where((completa) => completa).length;

  bool get estaVacia => seccionesCompletas == 0;
}
