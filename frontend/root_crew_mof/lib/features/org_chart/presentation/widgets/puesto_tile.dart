import 'package:flutter/material.dart';

import '../../domain/entities/puesto.dart';

/// Fila del listado de puestos.
class PuestoTile extends StatelessWidget {
  const PuestoTile({
    super.key,
    required this.puesto,
    required this.onTap,
    this.seleccionado = false,
  });

  final PuestoResumen puesto;
  final VoidCallback onTap;
  final bool seleccionado;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final inactivo = puesto.estado == EstadoPuesto.inactivo;
    final detalle = [
      puesto.codigo,
      puesto.areaNombre,
      if (puesto.reportaANombre != null) 'Reporta a ${puesto.reportaANombre}',
    ].join(' · ');

    return ListTile(
      selected: seleccionado,
      selectedTileColor: cs.secondaryContainer,
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: inactivo ? cs.surfaceContainerHighest : cs.primaryContainer,
        foregroundColor: inactivo ? cs.outline : cs.onPrimaryContainer,
        child: const Icon(Icons.badge_outlined),
      ),
      title: Text(puesto.nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(detalle, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Tooltip(
            message: puesto.tieneMof ? 'Tiene ficha MOF' : 'Sin ficha MOF',
            child: Icon(
              puesto.tieneMof ? Icons.task_alt : Icons.pending_outlined,
              size: 20,
              color: puesto.tieneMof ? cs.primary : cs.error,
            ),
          ),
          if (inactivo)
            Text(
              'Inactivo',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: cs.outline),
            ),
        ],
      ),
    );
  }
}
