import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/layout/breakpoints.dart';
import '../../domain/entities/puesto.dart';
import '../../domain/repositories/org_chart_repository.dart';
import '../controllers/puestos_controller.dart';
import '../widgets/comunes.dart';
import '../widgets/puesto_tile.dart';
import 'funciones_unidad_page.dart';
import 'puesto_detalle_page.dart';
import 'puesto_form_page.dart';

/// Listado de puestos por unidad de negocio, con búsqueda y filtro por área.
/// En escritorio muestra la ficha del puesto a la derecha (maestro-detalle).
class PuestosPage extends StatefulWidget {
  const PuestosPage({
    super.key,
    required this.repositorio,
    this.modoEjemplo = false,
    this.puedeEditar = true,
  });

  final OrgChartRepository repositorio;

  /// Muestra la etiqueta "Datos de ejemplo" cuando se usa el mock.
  final bool modoEjemplo;

  /// false: solo consulta (Gerente de Unidad). Oculta crear, editar y eliminar.
  final bool puedeEditar;

  @override
  State<PuestosPage> createState() => _PuestosPageState();
}

class _PuestosPageState extends State<PuestosPage> {
  late final PuestosController _c = PuestosController(widget.repositorio);
  final _busqueda = TextEditingController();
  Timer? _espera;
  int? _seleccionado;
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    _c.iniciar();
  }

  @override
  void dispose() {
    _espera?.cancel();
    _busqueda.dispose();
    _c.dispose();
    super.dispose();
  }

  void _alEscribir(String texto) {
    setState(() {}); // para mostrar u ocultar el botón de limpiar
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 350), () => _c.buscarTexto(texto));
  }

  void _limpiarBusqueda() {
    _espera?.cancel();
    _busqueda.clear();
    setState(() {});
    _c.buscarTexto('');
  }

  Future<void> _abrirFormulario({int? puestoId}) async {
    final guardado = await Navigator.of(context).push<PuestoDetalle>(
      MaterialPageRoute(
        builder: (_) => PuestoFormPage(
          repositorio: widget.repositorio,
          puestoId: puestoId,
          areaInicialId: _c.areaId ?? _c.unidadId,
        ),
      ),
    );
    if (!mounted || guardado == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(puestoId == null
            ? 'Puesto "${guardado.nombre}" creado.'
            : 'Cambios guardados en "${guardado.nombre}".'),
      ),
    );
    setState(() {
      _seleccionado = guardado.id;
      _revision++;
    });
    await _c.recargar();
  }

  Future<void> _abrirDetalle(int id, {required bool escritorio}) async {
    if (escritorio) {
      setState(() => _seleccionado = id);
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => PuestoDetallePage(
          repositorio: widget.repositorio,
          puestoId: id,
          puedeEditar: widget.puedeEditar,
        ),
      ),
    );
    if (mounted) await _c.recargar();
  }

  void _abrirFunciones() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => FuncionesUnidadPage(
          repositorio: widget.repositorio,
          unidades: _c.unidades,
          unidadInicialId: _c.unidadId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, restricciones) {
        final escritorio = restricciones.maxWidth >= Breakpoints.escritorio;
        final movil = restricciones.maxWidth < Breakpoints.movil;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Perfiles de puesto'),
            actions: [
              if (widget.modoEjemplo)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: movil
                      ? const Tooltip(
                          message: 'Datos de ejemplo',
                          child: Icon(Icons.science_outlined),
                        )
                      : const Chip(
                          avatar: Icon(Icons.science_outlined, size: 18),
                          label: Text('Datos de ejemplo'),
                        ),
                ),
              IconButton(
                tooltip: 'Funciones por unidad de negocio',
                icon: const Icon(Icons.view_list_outlined),
                onPressed: _abrirFunciones,
              ),
              IconButton(
                tooltip: 'Recargar',
                icon: const Icon(Icons.refresh),
                onPressed: _c.recargar,
              ),
            ],
          ),
          floatingActionButton: widget.puedeEditar
              ? FloatingActionButton.extended(
                  onPressed: () => _abrirFormulario(),
                  icon: const Icon(Icons.add),
                  label: const Text('Nuevo puesto'),
                )
              : null,
          body: escritorio
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(width: 440, child: _panelListado(escritorio: true)),
                    const VerticalDivider(width: 1),
                    Expanded(child: _panelDetalle()),
                  ],
                )
              : _panelListado(escritorio: false),
        );
      },
    );
  }

  Widget _panelListado({required bool escritorio}) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _filtros(),
          const Divider(height: 1),
          Expanded(child: _lista(escritorio: escritorio)),
        ],
      ),
    );
  }

  Widget _filtros() {
    final tema = Theme.of(context);
    final subareas = _c.subareasDeUnidad;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _busqueda,
            onChanged: _alEscribir,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Buscar por nombre o código',
              border: const OutlineInputBorder(),
              isDense: true,
              suffixIcon: _busqueda.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpiar',
                      icon: const Icon(Icons.close),
                      onPressed: _limpiarBusqueda,
                    ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Todas las unidades'),
                  selected: _c.unidadId == null,
                  onSelected: (_) => _c.seleccionarUnidad(null),
                ),
                for (final u in _c.unidades) ...[
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(u.nombre),
                    selected: _c.unidadId == u.id,
                    onSelected: (_) => _c.seleccionarUnidad(u.id),
                  ),
                ],
              ],
            ),
          ),
          if (subareas.isNotEmpty) ...[
            const SizedBox(height: 12),
            CampoDesplegable<int>(
              etiqueta: 'Área',
              valor: subareas.any((a) => a.id == _c.areaId) ? _c.areaId : null,
              textoVacio: 'Toda la unidad',
              opciones: [
                const DropdownMenuItem<int>(value: null, child: Text('Toda la unidad')),
                for (final a in subareas)
                  DropdownMenuItem<int>(
                    value: a.id,
                    child: Text(_c.arbol.ruta(a.id), overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: _c.seleccionarArea,
            ),
          ],
          const SizedBox(height: 8),
          Text(
            _c.cargando ? 'Buscando…' : '${_c.total} puesto${_c.total == 1 ? '' : 's'}',
            style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _lista({required bool escritorio}) {
    if (_c.cargando && _c.items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_c.error != null && _c.items.isEmpty) {
      return ErrorVista(mensaje: _c.error!, onReintentar: _c.recargar);
    }
    if (_c.items.isEmpty) {
      return const VistaVacia(
        icono: Icons.search_off,
        mensaje: 'No hay puestos con estos filtros.',
      );
    }
    final items = _c.items;
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: items.length + (_c.hayMas ? 1 : 0),
      separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
      itemBuilder: (context, i) {
        if (i == items.length) {
          return Padding(
            padding: const EdgeInsets.all(12),
            child: Center(
              child: _c.cargandoMas
                  ? const CircularProgressIndicator()
                  : OutlinedButton(
                      onPressed: _c.cargarMas,
                      child: const Text('Cargar más'),
                    ),
            ),
          );
        }
        final p = items[i];
        return PuestoTile(
          puesto: p,
          seleccionado: escritorio && p.id == _seleccionado,
          onTap: () => _abrirDetalle(p.id, escritorio: escritorio),
        );
      },
    );
  }

  Widget _panelDetalle() {
    final id = _seleccionado;
    if (id == null) {
      return const VistaVacia(
        icono: Icons.badge_outlined,
        mensaje: 'Selecciona un puesto para ver su ficha MOF.',
      );
    }
    return PuestoDetallePage(
      key: ValueKey('detalle-$id-$_revision'),
      repositorio: widget.repositorio,
      puestoId: id,
      embebido: true,
      puedeEditar: widget.puedeEditar,
      onEditar: () => _abrirFormulario(puestoId: id),
      onEliminado: () {
        setState(() => _seleccionado = null);
        _c.recargar();
      },
    );
  }
}
