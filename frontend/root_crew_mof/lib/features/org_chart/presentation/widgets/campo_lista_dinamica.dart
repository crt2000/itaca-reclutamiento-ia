import 'package:flutter/material.dart';

/// Maneja los textos de una lista editable (funciones, requisitos, etc.).
class ListaEditableController extends ChangeNotifier {
  ListaEditableController([List<String> iniciales = const []]) {
    for (final t in iniciales) {
      _items.add(TextEditingController(text: t));
    }
  }

  final List<TextEditingController> _items = [];

  List<TextEditingController> get items => List.unmodifiable(_items);

  /// Valores sin espacios sobrantes y sin filas vacías.
  List<String> get valores => _items
      .map((c) => c.text.trim())
      .where((t) => t.isNotEmpty)
      .toList();

  void agregar([String texto = '']) {
    _items.add(TextEditingController(text: texto));
    notifyListeners();
  }

  void quitar(int indice) {
    final c = _items.removeAt(indice);
    notifyListeners();
    // Se libera después de que el TextField desaparezca de pantalla.
    WidgetsBinding.instance.addPostFrameCallback((_) => c.dispose());
  }

  void reemplazar(List<String> valores) {
    for (final c in _items) {
      c.dispose();
    }
    _items
      ..clear()
      ..addAll(valores.map((v) => TextEditingController(text: v)));
    notifyListeners();
  }

  @override
  void dispose() {
    for (final c in _items) {
      c.dispose();
    }
    super.dispose();
  }
}

/// Campo de formulario con filas que se pueden agregar y quitar.
class CampoListaDinamica extends StatelessWidget {
  const CampoListaDinamica({
    super.key,
    required this.controller,
    required this.textoAgregar,
    this.hint,
    this.errorText,
    this.maxElementos = 50,
    this.onChanged,
  });

  final ListaEditableController controller;
  final String textoAgregar;
  final String? hint;
  final String? errorText;
  final int maxElementos;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final items = controller.items;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  'Sin elementos todavía.',
                  style: tema.textTheme.bodySmall
                      ?.copyWith(color: tema.colorScheme.outline),
                ),
              ),
            for (var i = 0; i < items.length; i++)
              Padding(
                key: ObjectKey(items[i]),
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: SizedBox(
                        width: 26,
                        child: Text(
                          '${i + 1}.',
                          style: TextStyle(color: tema.colorScheme.primary),
                        ),
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: items[i],
                        minLines: 1,
                        maxLines: 4,
                        maxLength: 500,
                        decoration: InputDecoration(
                          hintText: hint,
                          border: const OutlineInputBorder(),
                          isDense: true,
                          counterText: '',
                        ),
                        onChanged: (_) => onChanged?.call(),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Quitar',
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () {
                        controller.quitar(i);
                        onChanged?.call();
                      },
                    ),
                  ],
                ),
              ),
            if (errorText != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  errorText!,
                  style: tema.textTheme.bodySmall
                      ?.copyWith(color: tema.colorScheme.error),
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: items.length >= maxElementos
                    ? null
                    : () {
                        controller.agregar();
                        onChanged?.call();
                      },
                icon: const Icon(Icons.add),
                label: Text(textoAgregar),
              ),
            ),
          ],
        );
      },
    );
  }
}
