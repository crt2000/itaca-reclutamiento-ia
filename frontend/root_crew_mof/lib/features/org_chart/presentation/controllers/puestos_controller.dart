import 'package:flutter/foundation.dart';

import '../../domain/entities/area.dart';
import '../../domain/entities/puesto.dart';
import '../../domain/errors/org_exception.dart';
import '../../domain/repositories/org_chart_repository.dart';

/// Estado del listado de puestos: unidad de negocio, área, texto y paginación.
class PuestosController extends ChangeNotifier {
  PuestosController(this._repositorio);

  final OrgChartRepository _repositorio;

  ArbolAreas arbol = ArbolAreas(const []);
  List<PuestoResumen> items = const [];
  int total = 0;
  bool cargando = false;
  bool cargandoMas = false;
  String? error;

  int? unidadId;
  int? areaId;
  String texto = '';

  int _pagina = 1;
  int _paginas = 0;
  int _solicitud = 0;
  bool _cerrado = false;

  static const int tamanoPagina = 20;

  List<Area> get unidades => arbol.unidades;

  bool get hayMas => _pagina < _paginas;

  /// Subáreas de la unidad elegida (sin la unidad misma), en orden de árbol.
  List<Area> get subareasDeUnidad {
    final unidad = unidadId;
    if (unidad == null) return const [];
    final ids = arbol.descendientes(unidad);
    return arbol
        .enOrdenDeArbol()
        .where((a) => ids.contains(a.id) && a.id != unidad)
        .toList();
  }

  Future<void> iniciar() async {
    cargando = true;
    error = null;
    _notificar();
    try {
      arbol = ArbolAreas(await _repositorio.listarAreas());
    } on Object catch (e) {
      error = mensajeDeError(e);
      cargando = false;
      _notificar();
      return;
    }
    await buscar();
  }

  Future<void> seleccionarUnidad(int? id) {
    unidadId = id;
    areaId = null;
    return buscar();
  }

  Future<void> seleccionarArea(int? id) {
    areaId = id;
    return buscar();
  }

  Future<void> buscarTexto(String valor) {
    texto = valor.trim();
    return buscar();
  }

  Future<void> recargar() async {
    if (arbol.areas.isEmpty) return iniciar();
    try {
      arbol = ArbolAreas(await _repositorio.listarAreas());
    } on Object {
      // Si falla, se mantiene el árbol que ya teníamos.
    }
    await buscar();
  }

  FiltroPuestos _filtro(int pagina) => FiltroPuestos(
        texto: texto.isEmpty ? null : texto,
        areaId: areaId ?? unidadId,
        incluirSubareas: true,
        pagina: pagina,
        tamano: tamanoPagina,
      );

  Future<void> buscar() async {
    final solicitud = ++_solicitud;
    cargando = true;
    error = null;
    _notificar();
    try {
      final p = await _repositorio.listarPuestos(_filtro(1));
      if (solicitud != _solicitud) return;
      items = p.items;
      total = p.total;
      _pagina = p.pagina;
      _paginas = p.paginas;
    } on Object catch (e) {
      if (solicitud != _solicitud) return;
      error = mensajeDeError(e);
      items = const [];
      total = 0;
      _paginas = 0;
    }
    cargando = false;
    _notificar();
  }

  Future<void> cargarMas() async {
    if (!hayMas || cargandoMas || cargando) return;
    final solicitud = _solicitud;
    cargandoMas = true;
    _notificar();
    try {
      final p = await _repositorio.listarPuestos(_filtro(_pagina + 1));
      if (solicitud == _solicitud) {
        items = [...items, ...p.items];
        total = p.total;
        _pagina = p.pagina;
        _paginas = p.paginas;
      }
    } on Object catch (e) {
      error = mensajeDeError(e);
    }
    cargandoMas = false;
    _notificar();
  }

  void _notificar() {
    if (!_cerrado) notifyListeners();
  }

  @override
  void dispose() {
    _cerrado = true;
    super.dispose();
  }
}
