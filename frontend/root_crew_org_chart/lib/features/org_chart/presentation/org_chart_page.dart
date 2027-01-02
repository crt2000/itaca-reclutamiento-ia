import 'package:flutter/material.dart';
import 'package:graphview/GraphView.dart';
import 'package:provider/provider.dart';

import '../domain/org_models.dart';
import 'org_chart_controller.dart';

const _anchoEscritorio = 700.0;

class OrgChartPage extends StatelessWidget {
  const OrgChartPage({super.key, this.rolSimulado = true});

  /// true: muestra el selector de rol simulado (app independiente).
  /// false: el rol viene del login real (app integrada root_crew_mof).
  final bool rolSimulado;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<OrgChartController>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Organigrama'),
        actions: [
          if (rolSimulado)
            Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Tooltip(
              message: 'Rol simulado (se reemplaza por el login real)',
              child: DropdownButton<RolUsuario>(
                value: c.rol,
                underline: const SizedBox.shrink(),
                onChanged: (r) => r == null ? null : c.cambiarRol(r),
                items: [
                  for (final r in RolUsuario.values)
                    DropdownMenuItem(value: r, child: Text(r.etiqueta)),
                ],
              ),
            ),
          ),
        ],
      ),
      body: c.cargando
          ? const Center(child: CircularProgressIndicator())
          : c.error != null
              ? Center(child: Text(c.error!))
              : Column(
                  children: [
                    const _BarraEstado(),
                    if (c.aviso != null)
                      Container(
                        width: double.infinity,
                        color: Theme.of(context).colorScheme.tertiaryContainer,
                        padding: const EdgeInsets.all(10),
                        child: Text(c.aviso!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.w600)),
                      ),
                    const Divider(height: 1),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) => box.maxWidth >= _anchoEscritorio
                            ? const _VistaArbol()
                            : const _VistaListaMovil(),
                      ),
                    ),
                  ],
                ),
    );
  }
}

String _fecha(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} '
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

class _BarraEstado extends StatelessWidget {
  const _BarraEstado();

  @override
  Widget build(BuildContext context) {
    final c = context.watch<OrgChartController>();
    final validado = c.estado == EstadoOrganigrama.validado;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Chip(
            avatar: Icon(
              validado ? Icons.verified : Icons.edit_note,
              size: 18,
              color: validado ? Colors.green.shade800 : scheme.onSecondaryContainer,
            ),
            label: Text(validado ? 'VALIDADO' : 'BORRADOR'),
            backgroundColor:
                validado ? Colors.green.shade100 : scheme.secondaryContainer,
          ),
          if (validado)
            Text('Validó ${c.validadoPor} · ${_fecha(c.validadoEn!)}')
          else
            Text('${c.nodos.length} nodos · sin validar'),
          FilledButton.icon(
            onPressed: c.puedeValidar && !validado
                ? () => _confirmarValidacion(context, c)
                : null,
            icon: const Icon(Icons.verified_outlined),
            label: const Text('Validar organigrama'),
          ),
          if (!c.puedeValidar)
            Text(
              'Solo el Gerente de Unidad puede validar',
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ),
    );
  }
}

Future<void> _confirmarValidacion(
    BuildContext context, OrgChartController c) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Validar organigrama'),
      content: Text(
          'Se registrará a ${c.usuario} como quien valida, con la fecha y hora actual. '
          'Cualquier cambio posterior lo devolverá a borrador.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Validar')),
      ],
    ),
  );
  if (ok == true) await c.validar();
}

// ---------- Vista escritorio / tablet: árbol interactivo ----------

class _VistaArbol extends StatefulWidget {
  const _VistaArbol();

  @override
  State<_VistaArbol> createState() => _VistaArbolState();
}

class _VistaArbolState extends State<_VistaArbol> {
  late final BuchheimWalkerConfiguration _config = BuchheimWalkerConfiguration()
    ..siblingSeparation = 30
    ..levelSeparation = 60
    ..subtreeSeparation = 40
    ..orientation = BuchheimWalkerConfiguration.ORIENTATION_TOP_BOTTOM;

  Graph _construir(OrgChartController c) {
    final g = Graph()..isTree = true;
    final mapa = {for (final n in c.nodos) n.id: Node.Id(n.id)};
    for (final n in c.nodos) {
      g.addNode(mapa[n.id]!);
    }
    for (final n in c.nodos) {
      final p = n.padreId == null ? null : mapa[n.padreId];
      if (p != null) g.addEdge(p, mapa[n.id]!);
    }
    return g;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<OrgChartController>();
    if (c.nodos.isEmpty) {
      return Center(
        child: FilledButton.icon(
          onPressed: c.puedeEditar
              ? () => _dialogoNuevo(context, c, null)
              : null,
          icon: const Icon(Icons.add),
          label: const Text('Crear primera área'),
        ),
      );
    }
    return Stack(
      children: [
        GraphView.builder(
          key: ValueKey(c.version),
          graph: _construir(c),
          animated: false,
          autoZoomToFit: true,
          algorithm: BuchheimWalkerAlgorithm(_config, TreeEdgeRenderer(_config)),
          paint: Paint()
            ..color = Theme.of(context).colorScheme.outline
            ..strokeWidth = 1.5
            ..style = PaintingStyle.stroke,
          builder: (node) {
            final id = node.key!.value as String;
            final n = c.porId(id);
            if (n == null) return const SizedBox.shrink();
            return _TarjetaNodo(nodo: n);
          },
        ),
        const Positioned(
          right: 12,
          bottom: 12,
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(8),
              child: Text('Rueda/pellizco: zoom · Arrastra: mover vista · Toca un nodo: ficha y acciones'),
            ),
          ),
        ),
      ],
    );
  }
}

class _TarjetaNodo extends StatelessWidget {
  const _TarjetaNodo({required this.nodo});
  final OrgNodo nodo;

  @override
  Widget build(BuildContext context) {
    final esArea = nodo.tipo == TipoNodo.area;
    final scheme = Theme.of(context).colorScheme;

    Widget tarjeta({bool resaltar = false}) => Container(
          width: 160,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: resaltar
                ? scheme.tertiaryContainer
                : esArea
                    ? scheme.primaryContainer
                    : scheme.surface,
            border: Border.all(
                color: resaltar
                    ? scheme.tertiary
                    : esArea
                        ? scheme.primary
                        : scheme.outline,
                width: resaltar ? 2.5 : 1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(esArea ? Icons.apartment : Icons.badge_outlined, size: 18),
              const SizedBox(height: 4),
              Text(
                nodo.nombre,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ],
          ),
        );

    return InkWell(
      onTap: () => mostrarFichaNodo(context, nodo.id),
      borderRadius: BorderRadius.circular(10),
      child: tarjeta(),
    );
  }
}

// ---------- Vista móvil simplificada: lista jerárquica con scroll ----------

class _VistaListaMovil extends StatelessWidget {
  const _VistaListaMovil();

  @override
  Widget build(BuildContext context) {
    final c = context.watch<OrgChartController>();
    final filas = <Widget>[];
    void agregar(String? padre, int nivel) {
      for (final n in c.hijosDe(padre)) {
        filas.add(ListTile(
          contentPadding: EdgeInsets.only(left: 12.0 + nivel * 20, right: 8),
          dense: true,
          leading: Icon(
              n.tipo == TipoNodo.area ? Icons.apartment : Icons.badge_outlined),
          title: Text(n.nombre),
          subtitle: Text(n.tipo == TipoNodo.area ? 'Área' : 'Puesto'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => mostrarFichaNodo(context, n.id),
        ));
        agregar(n.id, nivel + 1);
      }
    }

    agregar(null, 0);
    if (filas.isEmpty) {
      return Center(
        child: FilledButton.icon(
          onPressed:
              c.puedeEditar ? () => _dialogoNuevo(context, c, null) : null,
          icon: const Icon(Icons.add),
          label: const Text('Crear primera área'),
        ),
      );
    }
    return ListView(children: filas);
  }
}

// ---------- Ficha del nodo + acciones del constructor ----------

void mostrarFichaNodo(BuildContext context, String id) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetCtx) => ChangeNotifierProvider.value(
      value: context.read<OrgChartController>(),
      child: _FichaNodo(id: id, padreCtx: context),
    ),
  );
}

class _FichaNodo extends StatelessWidget {
  const _FichaNodo({required this.id, required this.padreCtx});
  final String id;
  final BuildContext padreCtx;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<OrgChartController>();
    final n = c.porId(id);
    if (n == null) return const SizedBox.shrink();
    final padre = n.padreId == null ? null : c.porId(n.padreId!);
    final hijos = c.hijosDe(n.id);
    final esPuesto = n.tipo == TipoNodo.puesto;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(n.nombre, style: Theme.of(context).textTheme.titleLarge),
            Text(esPuesto ? 'Puesto' : 'Área'),
            const SizedBox(height: 8),
            Text('Reporta a: ${padre?.nombre ?? '— (raíz)'}'),
            Text('Dependientes directos: ${hijos.length}'),
            if (esPuesto) ...[
              const Divider(height: 24),
              Text('Ficha MOF (provisional)',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              const Text(
                  'Funciones principales, responsabilidades, competencias y '
                  'requisitos se mostrarán aquí cuando se conecte la API de '
                  'puestos (Dandy) y la vista de detalle (Dayana).'),
            ],
            if (esPuesto && c.accionPuesto?.call(context, n) != null) ...[
              const Divider(height: 24),
              c.accionPuesto!(context, n)!,
            ],
            if (c.puedeEditar) ...[
              const Divider(height: 24),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.add),
                    label: const Text('Agregar dependiente'),
                    onPressed: () {
                      Navigator.pop(context);
                      _dialogoNuevo(padreCtx, c, n.id);
                    },
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.edit),
                    label: const Text('Renombrar'),
                    onPressed: () {
                      Navigator.pop(context);
                      _dialogoRenombrar(padreCtx, c, n);
                    },
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.drive_file_move_outline),
                    label: const Text('Mover'),
                    onPressed: () {
                      Navigator.pop(context);
                      _dialogoMover(padreCtx, c, n);
                    },
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Eliminar'),
                    onPressed: () {
                      Navigator.pop(context);
                      _dialogoEliminar(padreCtx, c, n);
                    },
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Future<void> _dialogoNuevo(
    BuildContext context, OrgChartController c, String? padreId) async {
  final ctrl = TextEditingController();
  var tipo = TipoNodo.puesto;
  String? err;
  await showDialog<void>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (ctx, setSt) => AlertDialog(
        title: const Text('Nuevo nodo'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: ctrl,
              autofocus: true,
              decoration:
                  InputDecoration(labelText: 'Nombre *', errorText: err),
            ),
            const SizedBox(height: 12),
            SegmentedButton<TipoNodo>(
              segments: const [
                ButtonSegment(value: TipoNodo.puesto, label: Text('Puesto')),
                ButtonSegment(value: TipoNodo.area, label: Text('Área')),
              ],
              selected: {tipo},
              onSelectionChanged: (s) => setSt(() => tipo = s.first),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().isEmpty) {
                setSt(() => err = 'El nombre es obligatorio');
                return;
              }
              c.agregar(tipo: tipo, nombre: ctrl.text, padreId: padreId);
              Navigator.pop(ctx);
            },
            child: const Text('Agregar'),
          ),
        ],
      ),
    ),
  );
}

Future<void> _dialogoRenombrar(
    BuildContext context, OrgChartController c, OrgNodo n) async {
  final ctrl = TextEditingController(text: n.nombre);
  String? err;
  await showDialog<void>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (ctx, setSt) => AlertDialog(
        title: const Text('Renombrar'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(labelText: 'Nombre *', errorText: err),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().isEmpty) {
                setSt(() => err = 'El nombre es obligatorio');
                return;
              }
              c.renombrar(n.id, ctrl.text);
              Navigator.pop(ctx);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    ),
  );
}

Future<void> _dialogoMover(
    BuildContext context, OrgChartController c, OrgNodo n) async {
  final prohibidos = {n.id, ...c.descendientesDe(n.id)};
  final opciones = c.nodos.where((x) => !prohibidos.contains(x.id)).toList();
  String? destino = n.padreId;
  await showDialog<void>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (ctx, setSt) => AlertDialog(
        title: Text('Mover "${n.nombre}"'),
        content: DropdownButtonFormField<String?>(
          initialValue: destino,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Nuevo superior'),
          items: [
            const DropdownMenuItem(value: null, child: Text('— (raíz)')),
            for (final o in opciones)
              DropdownMenuItem(value: o.id, child: Text(o.nombre)),
          ],
          onChanged: (v) => setSt(() => destino = v),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              final ok = c.mover(n.id, destino);
              Navigator.pop(ctx);
              if (!ok) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Movimiento no permitido (crearía un ciclo)')));
              }
            },
            child: const Text('Mover'),
          ),
        ],
      ),
    ),
  );
}

Future<void> _dialogoEliminar(
    BuildContext context, OrgChartController c, OrgNodo n) async {
  final total = 1 + c.descendientesDe(n.id).length;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Eliminar'),
      content: Text(total == 1
          ? '¿Eliminar "${n.nombre}"?'
          : '¿Eliminar "${n.nombre}" y sus ${total - 1} dependientes?'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar')),
      ],
    ),
  );
  if (ok == true) c.eliminar(n.id);
}
