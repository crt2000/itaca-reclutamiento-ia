import 'package:flutter/material.dart';

import '../../domain/entities/area.dart';
import '../../domain/entities/puesto.dart';
import '../../domain/errors/org_exception.dart';
import '../../domain/repositories/org_chart_repository.dart';
import '../widgets/comunes.dart';

/// Funciones principales de todos los puestos de una unidad de negocio,
/// agrupadas por área.
class FuncionesUnidadPage extends StatefulWidget {
  const FuncionesUnidadPage({
    super.key,
    required this.repositorio,
    required this.unidades,
    this.unidadInicialId,
  });

  final OrgChartRepository repositorio;
  final List<Area> unidades;
  final int? unidadInicialId;

  @override
  State<FuncionesUnidadPage> createState() => _FuncionesUnidadPageState();
}

class _FuncionesUnidadPageState extends State<FuncionesUnidadPage> {
  int? _unidadId;
  bool _cargando = false;
  String? _error;
  List<PuestoDetalle> _puestos = const [];
  int _solicitud = 0;

  @override
  void initState() {
    super.initState();
    _unidadId = widget.unidadInicialId ??
        (widget.unidades.isEmpty ? null : widget.unidades.first.id);
    _cargar();
  }

  Future<void> _cargar() async {
    final unidad = _unidadId;
    if (unidad == null) return;
    final solicitud = ++_solicitud;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final pagina = await widget.repositorio.listarPuestos(
        FiltroPuestos(areaId: unidad, incluirSubareas: true, tamano: 100),
      );
      final detalles = await Future.wait(
        pagina.items.map((p) => widget.repositorio.obtenerPuesto(p.id)),
      );
      if (!mounted || solicitud != _solicitud) return;
      setState(() {
        _puestos = detalles;
        _cargando = false;
      });
    } on Object catch (e) {
      if (!mounted || solicitud != _solicitud) return;
      setState(() {
        _error = mensajeDeError(e);
        _cargando = false;
      });
    }
  }

  void _elegir(int id) {
    setState(() => _unidadId = id);
    _cargar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Funciones por unidad de negocio')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Row(
              children: [
                for (final u in widget.unidades) ...[
                  ChoiceChip(
                    label: Text(u.nombre),
                    selected: _unidadId == u.id,
                    onSelected: (_) => _elegir(u.id),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(child: _contenido()),
        ],
      ),
    );
  }

  Widget _contenido() {
    if (_unidadId == null) {
      return const VistaVacia(icono: Icons.apartment, mensaje: 'No hay unidades de negocio.');
    }
    if (_cargando) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorVista(mensaje: _error!, onReintentar: _cargar);
    if (_puestos.isEmpty) {
      return const VistaVacia(icono: Icons.badge_outlined, mensaje: 'Esta unidad no tiene puestos.');
    }

    final porArea = <String, List<PuestoDetalle>>{};
    for (final p in _puestos) {
      porArea.putIfAbsent(p.areaNombre, () => []).add(p);
    }
    final tema = Theme.of(context);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 32),
          children: [
            for (final grupo in porArea.entries) ...[
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8, top: 8),
                child: Row(
                  children: [
                    Icon(Icons.apartment_outlined, size: 20, color: tema.colorScheme.primary),
                    const SizedBox(width: 8),
                    Text(grupo.key, style: tema.textTheme.titleMedium),
                  ],
                ),
              ),
              ColumnaEspaciada(
                espacio: 10,
                children: [
                  for (final p in grupo.value)
                    SeccionCard(
                      titulo: '${p.nombre} · ${p.codigo}',
                      icono: Icons.badge_outlined,
                      subtitulo: p.reportaANombre == null
                          ? null
                          : 'Reporta a ${p.reportaANombre}',
                      child: p.mof == null
                          ? const TextoSinRegistrar(texto: 'Sin ficha MOF registrada')
                          : ListaNumerada(items: p.mof!.funcionesPrincipales),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}
