import 'package:flutter/material.dart';

import '../layout/breakpoints.dart';

/// Etiqueta "Datos de ejemplo" para la barra superior (mismo estilo que Dayana).
class ChipModoEjemplo extends StatelessWidget {
  const ChipModoEjemplo({super.key});

  @override
  Widget build(BuildContext context) {
    final movil = MediaQuery.sizeOf(context).width < Breakpoints.movil;
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: movil
          ? const Tooltip(message: 'Datos de ejemplo', child: Icon(Icons.science_outlined))
          : const Chip(
              avatar: Icon(Icons.science_outlined, size: 18),
              label: Text('Datos de ejemplo'),
            ),
    );
  }
}
