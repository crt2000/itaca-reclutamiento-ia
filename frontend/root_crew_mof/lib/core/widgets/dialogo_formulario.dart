import 'package:flutter/material.dart';

import '../network/api_exception.dart';
import 'aviso.dart';

/// Diálogo con un formulario que se guarda contra la API.
///
/// - Valida los campos antes de enviar.
/// - Bloquea los botones mientras guarda (evita envíos dobles).
/// - Muestra el error del servidor dentro del diálogo, sin cerrarlo,
///   para que el usuario corrija sin volver a escribir todo.
/// - Devuelve el resultado de [guardar] al cerrarse (null si se cancela).
/// - Libera [controladores] cuando el diálogo termina de cerrarse (no antes:
///   la animación de salida todavía los usa).
Future<T?> mostrarDialogoFormulario<T>(
  BuildContext context, {
  required String titulo,
  required String textoGuardar,
  required List<Widget> Function(BuildContext context, bool guardando) campos,
  required Future<T> Function() guardar,
  IconData? icono,
  String? descripcion,
  List<TextEditingController> controladores = const [],
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DialogoFormulario<T>(
      titulo: titulo,
      textoGuardar: textoGuardar,
      campos: campos,
      guardar: guardar,
      icono: icono,
      descripcion: descripcion,
      controladores: controladores,
    ),
  );
}

class _DialogoFormulario<T> extends StatefulWidget {
  const _DialogoFormulario({
    required this.titulo,
    required this.textoGuardar,
    required this.campos,
    required this.guardar,
    this.icono,
    this.descripcion,
    this.controladores = const [],
  });

  final String titulo;
  final String textoGuardar;
  final List<Widget> Function(BuildContext context, bool guardando) campos;
  final Future<T> Function() guardar;
  final IconData? icono;
  final String? descripcion;
  final List<TextEditingController> controladores;

  @override
  State<_DialogoFormulario<T>> createState() => _DialogoFormularioState<T>();
}

class _DialogoFormularioState<T> extends State<_DialogoFormulario<T>> {
  final _form = GlobalKey<FormState>();
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    for (final c in widget.controladores) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _enviar() async {
    if (_guardando) return;
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _guardando = true);
    try {
      final r = await widget.guardar();
      if (mounted) Navigator.of(context).pop(r);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = mensajeParaUsuario(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return AlertDialog(
      icon: widget.icono == null ? null : Icon(widget.icono),
      title: Text(widget.titulo),
      scrollable: true,
      content: SizedBox(
        width: 420,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.descripcion != null) ...[
                Text(
                  widget.descripcion!,
                  style: tema.textTheme.bodyMedium
                      ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
              ],
              if (_error != null) ...[
                Aviso(mensaje: _error!, icono: Icons.error_outline, tono: TonoAviso.error),
                const SizedBox(height: 16),
              ],
              for (final (i, campo) in widget.campos(context, _guardando).indexed) ...[
                if (i > 0) const SizedBox(height: 16),
                campo,
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _guardando ? null : _enviar,
          child: _guardando
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(widget.textoGuardar),
        ),
      ],
    );
  }
}
