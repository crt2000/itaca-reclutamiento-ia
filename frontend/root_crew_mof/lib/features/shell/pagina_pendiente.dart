import 'package:flutter/material.dart';

import '../../core/widgets/chip_modo_ejemplo.dart';

/// Sección reservada para un módulo que aún no se integra.
class PaginaPendiente extends StatelessWidget {
  const PaginaPendiente({
    super.key,
    required this.titulo,
    required this.icono,
    required this.mensaje,
    this.modoEjemplo = false,
  });

  final String titulo;
  final IconData icono;
  final String mensaje;
  final bool modoEjemplo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(titulo),
        actions: [if (modoEjemplo) const ChipModoEjemplo()],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icono, size: 56, color: cs.outline),
                const SizedBox(height: 16),
                Text(titulo, style: tema.textTheme.titleLarge, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(
                  mensaje,
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
