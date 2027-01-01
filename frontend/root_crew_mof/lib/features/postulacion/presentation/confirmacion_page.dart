import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/utils/fechas.dart';
import '../../../core/widgets/chip_modo_ejemplo.dart';
import '../domain/postulacion.dart';
import 'widgets_portal.dart';

/// S7-3 · Postulación recibida: muestra el código de seguimiento (S7-4, Edu).
class ConfirmacionPage extends StatelessWidget {
  const ConfirmacionPage({
    super.key,
    required this.confirmacion,
    this.alSeguirPostulacion,
    this.modoEjemplo = false,
  });

  final ConfirmacionPostulacion confirmacion;
  final void Function(String? codigo)? alSeguirPostulacion;
  final bool modoEjemplo;

  Future<void> _copiar(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: confirmacion.codigo));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Código copiado.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final c = confirmacion;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Postulación enviada'),
        actions: [if (modoEjemplo) const ChipModoEjemplo()],
      ),
      body: MarcoPortal(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
          children: [
            Icon(Icons.check_circle, size: 72, color: cs.primary),
            const SizedBox(height: 16),
            Text(
              '¡Listo! Recibimos tu postulación',
              textAlign: TextAlign.center,
              style: tema.textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              '${c.puesto} · ${c.empresa}',
              textAlign: TextAlign.center,
              style: tema.textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Text('Tu código de seguimiento',
                      style: tema.textTheme.labelLarge?.copyWith(color: cs.onPrimaryContainer)),
                  const SizedBox(height: 6),
                  SelectableText(
                    c.codigo,
                    textAlign: TextAlign.center,
                    style: tema.textTheme.headlineMedium?.copyWith(
                      color: cs.onPrimaryContainer,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => _copiar(context),
                    icon: const Icon(Icons.copy, size: 18),
                    label: const Text('Copiar código'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              [
                'Guárdalo: con él puedes ver en qué etapa está tu proceso.',
                if (c.email != null && c.email!.isNotEmpty)
                  'También te lo enviamos a ${c.email}.',
                'Recibida el ${formatearFechaHora(c.recibidaEn)}.',
              ].join(' '),
              textAlign: TextAlign.center,
              style: tema.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 24),
            if (alSeguirPostulacion != null)
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () => alSeguirPostulacion!(c.codigo),
                icon: const Icon(Icons.manage_search),
                label: const Text('Seguir mi postulación'),
              ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Volver a la convocatoria'),
            ),
          ],
        ),
      ),
    );
  }
}
