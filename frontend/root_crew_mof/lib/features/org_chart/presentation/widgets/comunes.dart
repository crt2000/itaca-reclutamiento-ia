import 'package:flutter/material.dart';

import '../../domain/entities/puesto.dart';

/// Tarjeta de sección (formulario y ficha).
class SeccionCard extends StatelessWidget {
  const SeccionCard({
    super.key,
    required this.titulo,
    required this.icono,
    required this.child,
    this.subtitulo,
    this.requerido = false,
  });

  final String titulo;
  final IconData icono;
  final Widget child;
  final String? subtitulo;
  final bool requerido;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: tema.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icono, size: 20, color: tema.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    requerido ? '$titulo *' : titulo,
                    style: tema.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            if (subtitulo != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitulo!,
                style: tema.textTheme.bodySmall
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

/// Apila widgets con separación vertical.
class ColumnaEspaciada extends StatelessWidget {
  const ColumnaEspaciada({super.key, required this.children, this.espacio = 12});

  final List<Widget> children;
  final double espacio;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(height: espacio),
          children[i],
        ],
      ],
    );
  }
}

class EstadoChip extends StatelessWidget {
  const EstadoChip({super.key, required this.estado});

  final EstadoPuesto estado;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final activo = estado == EstadoPuesto.activo;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: activo ? cs.primaryContainer : cs.errorContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        estado.etiqueta,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: activo ? cs.onPrimaryContainer : cs.onErrorContainer,
            ),
      ),
    );
  }
}

class IndicadorCompletitud extends StatelessWidget {
  const IndicadorCompletitud({super.key, required this.valor});

  /// 0 a 1.
  final double valor;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final porcentaje = (valor * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Completitud del perfil', style: tema.textTheme.labelLarge),
            ),
            Text(
              '$porcentaje %',
              style: tema.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: valor, minHeight: 8),
        ),
      ],
    );
  }
}

class ErrorVista extends StatelessWidget {
  const ErrorVista({super.key, required this.mensaje, this.onReintentar});

  final String mensaje;
  final VoidCallback? onReintentar;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined,
                size: 48, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 12),
            Text(mensaje, textAlign: TextAlign.center),
            if (onReintentar != null) ...[
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: onReintentar,
                child: const Text('Reintentar'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class VistaVacia extends StatelessWidget {
  const VistaVacia({super.key, required this.icono, required this.mensaje});

  final IconData icono;
  final String mensaje;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 48, color: cs.outline),
            const SizedBox(height: 12),
            Text(
              mensaje,
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Desplegable con etiqueta, borde y mensaje de error (estilo campo de formulario).
class CampoDesplegable<T> extends StatelessWidget {
  const CampoDesplegable({
    super.key,
    required this.etiqueta,
    required this.valor,
    required this.opciones,
    required this.onChanged,
    this.error,
    this.textoVacio = 'Selecciona…',
    this.selectedItemBuilder,
  });

  final String etiqueta;
  final T? valor;
  final List<DropdownMenuItem<T>> opciones;
  final ValueChanged<T?>? onChanged;
  final String? error;
  final String textoVacio;
  final DropdownButtonBuilder? selectedItemBuilder;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      isEmpty: false,
      decoration: InputDecoration(
        labelText: etiqueta,
        errorText: error,
        border: const OutlineInputBorder(),
        isDense: true,
        contentPadding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: valor,
          isExpanded: true,
          isDense: true,
          hint: Text(textoVacio),
          items: opciones,
          onChanged: onChanged,
          selectedItemBuilder: selectedItemBuilder,
        ),
      ),
    );
  }
}

/// Lista numerada de solo lectura.
class ListaNumerada extends StatelessWidget {
  const ListaNumerada({super.key, required this.items, this.vinetas = false});

  final List<String> items;
  final bool vinetas;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const TextoSinRegistrar();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 26,
                  child: Text(
                    vinetas ? '•' : '${i + 1}.',
                    style: TextStyle(color: Theme.of(context).colorScheme.primary),
                  ),
                ),
                Expanded(child: Text(items[i])),
              ],
            ),
          ),
      ],
    );
  }
}

class TextoSinRegistrar extends StatelessWidget {
  const TextoSinRegistrar({super.key, this.texto = 'Sin registrar'});

  final String texto;

  @override
  Widget build(BuildContext context) => Text(
        texto,
        style: TextStyle(
          fontStyle: FontStyle.italic,
          color: Theme.of(context).colorScheme.outline,
        ),
      );
}
