import 'package:flutter/material.dart';

import '../../domain/entities/puesto.dart';
import '../../domain/errors/org_exception.dart';
import '../../domain/repositories/org_chart_repository.dart';
import '../widgets/comunes.dart';
import '../widgets/ficha_puesto_view.dart';
import 'puesto_form_page.dart';

/// Detalle del puesto. Se usa como pantalla completa (celular) o
/// incrustada en el panel derecho (escritorio, [embebido] = true).
class PuestoDetallePage extends StatefulWidget {
  const PuestoDetallePage({
    super.key,
    required this.repositorio,
    required this.puestoId,
    this.embebido = false,
    this.puedeEditar = true,
    this.onEditar,
    this.onEliminado,
  });

  final OrgChartRepository repositorio;
  final int puestoId;
  final bool embebido;

  /// false: solo consulta (Gerente de Unidad). Oculta editar y eliminar.
  final bool puedeEditar;

  /// En modo embebido, la página padre abre el formulario.
  final VoidCallback? onEditar;
  final VoidCallback? onEliminado;

  @override
  State<PuestoDetallePage> createState() => _PuestoDetallePageState();
}

class _PuestoDetallePageState extends State<PuestoDetallePage> {
  PuestoDetalle? _puesto;
  String? _error;
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final p = await widget.repositorio.obtenerPuesto(widget.puestoId);
      if (!mounted) return;
      setState(() {
        _puesto = p;
        _cargando = false;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _error = mensajeDeError(e);
        _cargando = false;
      });
    }
  }

  Future<void> _editar() async {
    if (widget.onEditar != null) {
      widget.onEditar!();
      return;
    }
    final guardado = await Navigator.of(context).push<PuestoDetalle>(
      MaterialPageRoute(
        builder: (_) => PuestoFormPage(
          repositorio: widget.repositorio,
          puestoId: widget.puestoId,
        ),
      ),
    );
    if (!mounted || guardado == null) return;
    setState(() => _puesto = guardado);
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Cambios guardados.')));
  }

  Future<void> _eliminar() async {
    final nombre = _puesto?.nombre ?? 'este puesto';
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar puesto'),
        content: Text('¿Seguro que quieres eliminar "$nombre"? '
            'Esta acción no se puede deshacer.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    try {
      await widget.repositorio.eliminarPuesto(widget.puestoId);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('"$nombre" eliminado.')));
      if (widget.onEliminado != null) {
        widget.onEliminado!();
      } else {
        Navigator.of(context).pop();
      }
    } on Object catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(mensajeDeError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget contenido;
    if (_cargando) {
      contenido = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      contenido = ErrorVista(mensaje: _error!, onReintentar: _cargar);
    } else {
      contenido = FichaPuestoView(puesto: _puesto!);
    }

    final acciones = <Widget>[
      if (widget.puedeEditar) ...[
        IconButton(
          tooltip: 'Editar',
          icon: const Icon(Icons.edit_outlined),
          onPressed: _puesto == null ? null : _editar,
        ),
        IconButton(
          tooltip: 'Eliminar',
          icon: const Icon(Icons.delete_outline),
          onPressed: _puesto == null ? null : _eliminar,
        ),
      ],
    ];

    if (widget.embebido) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Ficha del puesto',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                ...acciones,
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(child: contenido),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_puesto?.nombre ?? 'Puesto'),
        actions: acciones,
      ),
      body: contenido,
    );
  }
}
