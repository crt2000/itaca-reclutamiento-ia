import 'package:flutter/material.dart';

import '../../../core/utils/formato.dart';
import '../domain/oferta_publica.dart';

/// Ancho cómodo de lectura: en celular ocupa todo; en escritorio queda centrado.
class MarcoPortal extends StatelessWidget {
  const MarcoPortal({super.key, required this.child, this.anchoMaximo = 640});

  final Widget child;
  final double anchoMaximo;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        // Alto = el del contenido: así sirve también dentro de una barra inferior.
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: anchoMaximo),
          child: child,
        ),
      );
}

/// Etiquetas cortas de una oferta: unidad, lugar, modalidad, vacantes, cierre.
class DatosOferta extends StatelessWidget {
  const DatosOferta({super.key, required this.oferta});

  final OfertaPublica oferta;

  @override
  Widget build(BuildContext context) {
    final o = oferta;
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        if (o.unidad != null) _Etiqueta(icono: Icons.apartment_outlined, texto: o.unidad!),
        if (o.ubicacion != null) _Etiqueta(icono: Icons.place_outlined, texto: o.ubicacion!),
        if (o.modalidad != null) _Etiqueta(icono: Icons.laptop_chromebook_outlined, texto: o.modalidad!),
        _Etiqueta(icono: Icons.group_outlined, texto: plural(o.vacantes, 'vacante')),
        if (o.cierraEn != null)
          _Etiqueta(icono: Icons.event_outlined, texto: 'Hasta el ${formatearFecha(o.cierraEn)}'),
      ],
    );
  }
}

class _Etiqueta extends StatelessWidget {
  const _Etiqueta({required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 16, color: cs.onSurfaceVariant),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              texto,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(color: cs.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}
