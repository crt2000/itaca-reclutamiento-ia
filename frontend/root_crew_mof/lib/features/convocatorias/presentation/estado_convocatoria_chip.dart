import 'package:flutter/material.dart';

import '../domain/convocatoria.dart';

/// Etiqueta de color con el estado de una convocatoria.
class EstadoConvocatoriaChip extends StatelessWidget {
  const EstadoConvocatoriaChip({super.key, required this.estado});

  final EstadoConvocatoria estado;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (fondo, texto) = switch (estado) {
      EstadoConvocatoria.borrador => (cs.surfaceContainerHighest, cs.onSurfaceVariant),
      EstadoConvocatoria.enRevision => (cs.tertiaryContainer, cs.onTertiaryContainer),
      EstadoConvocatoria.publicada => (cs.primaryContainer, cs.onPrimaryContainer),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(12)),
      child: Text(
        estado.etiqueta,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: texto),
      ),
    );
  }
}
