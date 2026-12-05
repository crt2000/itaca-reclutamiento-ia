import 'package:flutter/material.dart';

enum TonoAviso { info, error, exito }

/// Mensaje en línea (no se pierde como un SnackBar).
class Aviso extends StatelessWidget {
  const Aviso({super.key, required this.mensaje, required this.icono, this.tono = TonoAviso.info});

  final String mensaje;
  final IconData icono;
  final TonoAviso tono;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (fondo, texto) = switch (tono) {
      TonoAviso.error => (cs.errorContainer, cs.onErrorContainer),
      TonoAviso.exito => (cs.primaryContainer, cs.onPrimaryContainer),
      TonoAviso.info => (cs.secondaryContainer, cs.onSecondaryContainer),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(10)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icono, color: texto, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(mensaje, style: TextStyle(color: texto))),
          ],
        ),
      ),
    );
  }
}
