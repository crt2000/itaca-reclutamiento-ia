import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/utils/formato.dart';
import '../../../core/widgets/chip_modo_ejemplo.dart';
import '../../org_chart/presentation/widgets/comunes.dart';
import '../data/auditoria_repository.dart';
import '../domain/registro_auditoria.dart';

/// Historial de cambios de áreas, puestos y organigrama, con filtros.
class AuditoriaPage extends StatefulWidget {
  const AuditoriaPage({super.key, required this.repositorio, this.modoEjemplo = false});

  final AuditoriaRepository repositorio;
  final bool modoEjemplo;

  @override
  State<AuditoriaPage> createState() => _AuditoriaPageState();
}

class _AuditoriaPageState extends State<AuditoriaPage> {
  final _usuario = TextEditingController();
  Timer? _espera;
  EntidadAuditoria? _entidad;
  AccionAuditoria? _accion;
  DateTimeRange? _rango;

  List<RegistroAuditoria> _items = const [];
  int _total = 0;
  int _pagina = 1;
  int _paginas = 0;
  bool _cargando = true;
  bool _cargandoMas = false;
  String? _error;
  int _solicitud = 0;

  FiltroAuditoria get _filtro => FiltroAuditoria(
        usuario: _usuario.text.trim(),
        entidad: _entidad,
        accion: _accion,
        desde: _rango?.start,
        hasta: _rango?.end,
      );

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _espera?.cancel();
    _usuario.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    final n = ++_solicitud;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final p = await widget.repositorio.listar(_filtro);
      if (!mounted || n != _solicitud) return;
      setState(() {
        _items = p.items;
        _total = p.total;
        _pagina = p.pagina;
        _paginas = p.paginas;
        _cargando = false;
      });
    } on Object catch (e) {
      if (!mounted || n != _solicitud) return;
      setState(() {
        _error = mensajeParaUsuario(e);
        _items = const [];
        _cargando = false;
      });
    }
  }

  Future<void> _cargarMas() async {
    if (_cargandoMas || _pagina >= _paginas) return;
    final n = _solicitud;
    setState(() => _cargandoMas = true);
    try {
      final p = await widget.repositorio.listar(_filtro, pagina: _pagina + 1);
      if (!mounted || n != _solicitud) return;
      setState(() {
        _items = [..._items, ...p.items];
        _pagina = p.pagina;
        _paginas = p.paginas;
        _total = p.total;
      });
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mensajeParaUsuario(e))));
      }
    } finally {
      if (mounted) setState(() => _cargandoMas = false);
    }
  }

  void _alEscribir(String _) {
    setState(() {});
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 350), _cargar);
  }

  Future<void> _elegirFechas() async {
    final hoy = DateTime.now();
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(hoy.year, hoy.month, hoy.day),
      initialDateRange: _rango,
      helpText: 'Filtrar por fechas',
      saveText: 'Aplicar',
    );
    if (r == null) return;
    setState(() => _rango = r);
    _cargar();
  }

  void _limpiar() {
    _espera?.cancel();
    _usuario.clear();
    setState(() {
      _entidad = null;
      _accion = null;
      _rango = null;
    });
    _cargar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Historial de cambios'),
        actions: [
          if (widget.modoEjemplo) const ChipModoEjemplo(),
          IconButton(tooltip: 'Recargar', icon: const Icon(Icons.refresh), onPressed: _cargar),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _filtros(),
          if (_cargando) const LinearProgressIndicator(minHeight: 2) else const SizedBox(height: 2),
          Expanded(child: _resultado()),
        ],
      ),
    );
  }

  Widget _filtros() {
    final hayFiltros = !_filtro.vacio;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 240,
            child: TextField(
              controller: _usuario,
              onChanged: _alEscribir,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.person_search_outlined),
                labelText: 'Usuario',
                hintText: 'Nombre de quien hizo el cambio',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          SizedBox(
            width: 180,
            child: CampoDesplegable<EntidadAuditoria?>(
              etiqueta: 'Entidad',
              valor: _entidad,
              opciones: [
                const DropdownMenuItem(value: null, child: Text('Todas')),
                for (final e in EntidadAuditoria.values)
                  DropdownMenuItem(value: e, child: Text(e.etiqueta)),
              ],
              onChanged: (v) {
                setState(() => _entidad = v);
                _cargar();
              },
            ),
          ),
          SizedBox(
            width: 180,
            child: CampoDesplegable<AccionAuditoria?>(
              etiqueta: 'Acción',
              valor: _accion,
              opciones: [
                const DropdownMenuItem(value: null, child: Text('Todas')),
                for (final a in AccionAuditoria.values)
                  DropdownMenuItem(value: a, child: Text(a.etiqueta)),
              ],
              onChanged: (v) {
                setState(() => _accion = v);
                _cargar();
              },
            ),
          ),
          OutlinedButton.icon(
            onPressed: _elegirFechas,
            icon: const Icon(Icons.date_range_outlined),
            label: Text(_rango == null
                ? 'Todas las fechas'
                : '${formatearFecha(_rango!.start)} – ${formatearFecha(_rango!.end)}'),
          ),
          if (hayFiltros)
            TextButton.icon(
              onPressed: _limpiar,
              icon: const Icon(Icons.filter_alt_off_outlined),
              label: const Text('Limpiar filtros'),
            ),
        ],
      ),
    );
  }

  Widget _resultado() {
    if (_error != null) return ErrorVista(mensaje: _error!, onReintentar: _cargar);
    if (!_cargando && _items.isEmpty) {
      return VistaVacia(
        icono: Icons.history_toggle_off,
        mensaje: _filtro.vacio
            ? 'Todavía no hay cambios registrados.'
            : 'No hay cambios con estos filtros.',
      );
    }
    final pie = Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        children: [
          Text('Mostrando ${_items.length} de ${plural(_total, 'cambio')}',
              style: Theme.of(context).textTheme.bodySmall),
          if (_pagina < _paginas) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _cargandoMas ? null : _cargarMas,
              child: _cargandoMas
                  ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Cargar más'),
            ),
          ],
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, c) => c.maxWidth >= 900
          ? SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(children: [_TablaAuditoria(items: _items), pie]),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              itemCount: _items.length + 1,
              itemBuilder: (_, i) => i == _items.length ? pie : _TarjetaRegistro(registro: _items[i]),
            ),
    );
  }
}

class _AccionChip extends StatelessWidget {
  const _AccionChip({required this.accion});

  final AccionAuditoria accion;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (fondo, color, icono) = switch (accion) {
      AccionAuditoria.crear => (cs.primaryContainer, cs.onPrimaryContainer, Icons.add),
      AccionAuditoria.editar => (cs.secondaryContainer, cs.onSecondaryContainer, Icons.edit_outlined),
      AccionAuditoria.eliminar => (cs.errorContainer, cs.onErrorContainer, Icons.delete_outline),
      AccionAuditoria.validar => (cs.tertiaryContainer, cs.onTertiaryContainer, Icons.verified_outlined),
      AccionAuditoria.importar => (cs.surfaceContainerHighest, cs.onSurface, Icons.upload_file_outlined),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 14, color: color),
          const SizedBox(width: 4),
          Text(accion.etiqueta, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color)),
        ],
      ),
    );
  }
}

class _Valor extends StatelessWidget {
  const _Valor({required this.texto, this.anterior = false});

  final String? texto;
  final bool anterior;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (texto == null) return Text('—', style: TextStyle(color: cs.outline));
    return Text(
      texto!,
      style: anterior
          ? TextStyle(color: cs.onSurfaceVariant, decoration: TextDecoration.lineThrough)
          : const TextStyle(fontWeight: FontWeight.w600),
    );
  }
}

class _TablaAuditoria extends StatelessWidget {
  const _TablaAuditoria({required this.items});

  final List<RegistroAuditoria> items;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        border: Border.all(color: cs.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: c.maxWidth),
            child: DataTable(
              headingRowColor: WidgetStatePropertyAll(cs.surfaceContainerHigh),
              dataRowMinHeight: 52,
              dataRowMaxHeight: double.infinity,
              columnSpacing: 20,
              columns: const [
                DataColumn(label: Text('Fecha y hora')),
                DataColumn(label: Text('Usuario')),
                DataColumn(label: Text('Acción')),
                DataColumn(label: Text('Entidad')),
                DataColumn(label: Text('Campo')),
                DataColumn(label: Text('Valor anterior')),
                DataColumn(label: Text('Valor nuevo')),
              ],
              rows: [
                for (final r in items)
                  DataRow(cells: [
                    DataCell(Text(formatearFechaHora(r.fecha))),
                    DataCell(Text(r.usuarioNombre)),
                    DataCell(_AccionChip(accion: r.accion)),
                    DataCell(
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.entidadNombre),
                          Text(r.entidad.etiqueta,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                        ],
                      ),
                    ),
                    DataCell(Text(r.campoLegible ?? '—')),
                    DataCell(_limitado(_Valor(texto: r.valorAnterior, anterior: true))),
                    DataCell(_limitado(_Valor(texto: r.valorNuevo))),
                  ]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Widget _limitado(Widget w) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 260),
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: w),
      );
}

class _TarjetaRegistro extends StatelessWidget {
  const _TarjetaRegistro({required this.registro});

  final RegistroAuditoria registro;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final r = registro;
    final hayValores = r.valorAnterior != null || r.valorNuevo != null;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cs.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _AccionChip(accion: r.accion),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('${r.entidad.etiqueta}: ${r.entidadNombre}',
                      overflow: TextOverflow.ellipsis, style: tema.textTheme.titleSmall),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text('${r.usuarioNombre} · ${formatearFechaHora(r.fecha)}',
                style: tema.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            if (r.campoLegible != null || hayValores) ...[
              const SizedBox(height: 8),
              if (r.campoLegible != null) Text(r.campoLegible!, style: tema.textTheme.labelLarge),
              if (hayValores)
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    _Valor(texto: r.valorAnterior, anterior: true),
                    Icon(Icons.arrow_forward, size: 16, color: cs.outline),
                    _Valor(texto: r.valorNuevo),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}
