enum TipoArea {
  unidadNegocio('unidad_negocio', 'Unidad de negocio'),
  gerencia('gerencia', 'Gerencia'),
  departamento('departamento', 'Departamento'),
  area('area', 'Área'),
  equipo('equipo', 'Equipo');

  const TipoArea(this.valorApi, this.etiqueta);

  final String valorApi;
  final String etiqueta;

  static TipoArea desdeApi(String? valor) => TipoArea.values.firstWhere(
        (t) => t.valorApi == valor,
        orElse: () => TipoArea.area,
      );
}

/// Área o unidad de negocio. Las que no tienen padre son unidades de negocio.
class Area {
  const Area({
    required this.id,
    required this.nombre,
    required this.tipo,
    this.codigo,
    this.descripcion,
    this.areaPadreId,
    this.activo = true,
  });

  final int id;
  final String nombre;
  final TipoArea tipo;
  final String? codigo;
  final String? descripcion;
  final int? areaPadreId;
  final bool activo;

  bool get esRaiz => areaPadreId == null;
}

/// Ayuda a recorrer la jerarquía de áreas (padre → hijas).
class ArbolAreas {
  ArbolAreas(List<Area> areas)
      : areas = List.unmodifiable(areas),
        _porId = {for (final a in areas) a.id: a};

  final List<Area> areas;
  final Map<int, Area> _porId;

  Area? porId(int? id) => id == null ? null : _porId[id];

  List<Area> get unidades =>
      areas.where((a) => a.esRaiz).toList()..sort(_porNombre);

  List<Area> hijas(int id) =>
      areas.where((a) => a.areaPadreId == id).toList()..sort(_porNombre);

  /// El área y todas sus subáreas (a cualquier nivel).
  Set<int> descendientes(int id) {
    final resultado = <int>{id};
    final pendientes = <int>[id];
    while (pendientes.isNotEmpty) {
      final actual = pendientes.removeLast();
      for (final h in areas.where((a) => a.areaPadreId == actual)) {
        if (resultado.add(h.id)) pendientes.add(h.id);
      }
    }
    return resultado;
  }

  int profundidad(int id) {
    var nivel = 0;
    var actual = _porId[id];
    final vistos = <int>{};
    while (actual != null &&
        actual.areaPadreId != null &&
        vistos.add(actual.id)) {
      nivel++;
      actual = _porId[actual.areaPadreId];
    }
    return nivel;
  }

  /// "Marketing › Diseño y Contenidos"
  String ruta(int id) {
    final nombres = <String>[];
    var actual = _porId[id];
    final vistos = <int>{};
    while (actual != null && vistos.add(actual.id)) {
      nombres.insert(0, actual.nombre);
      actual = _porId[actual.areaPadreId];
    }
    return nombres.join(' › ');
  }

  /// Padre antes que hijas: útil para listas desplegables con sangría.
  List<Area> enOrdenDeArbol() {
    final resultado = <Area>[];
    final vistos = <int>{};
    void visitar(Area a) {
      if (!vistos.add(a.id)) return;
      resultado.add(a);
      for (final h in hijas(a.id)) {
        visitar(h);
      }
    }

    for (final u in unidades) {
      visitar(u);
    }
    return resultado;
  }

  static int _porNombre(Area a, Area b) =>
      a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase());
}
