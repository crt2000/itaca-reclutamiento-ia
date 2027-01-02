import 'package:flutter/material.dart';

import '../../../../core/utils/fechas.dart';
import '../../domain/entities/proceso.dart';
import '../../domain/entities/puesto.dart';
import 'comunes.dart';

/// Ficha de lectura del puesto con su MOF (la "ficha ejecutiva").
class FichaPuestoView extends StatelessWidget {
  const FichaPuestoView({super.key, required this.puesto, this.desplazable = true});

  final PuestoDetalle puesto;

  /// false: se dibuja como columna, para meterla dentro de otra lista
  /// (p. ej. en "Solicitar personal", en celular).
  final bool desplazable;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final mof = puesto.mof;

    final encabezado = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(puesto.nombre, style: tema.textTheme.headlineSmall),
        const SizedBox(height: 10),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _Dato(icono: Icons.tag, texto: puesto.codigo),
            _Dato(icono: Icons.apartment_outlined, texto: puesto.areaNombre),
            _Dato(
              icono: Icons.supervisor_account_outlined,
              texto: puesto.reportaANombre == null
                  ? 'Sin jefe directo'
                  : 'Reporta a ${puesto.reportaANombre}',
            ),
            EstadoChip(estado: puesto.estado),
          ],
        ),
        const SizedBox(height: 16),
        IndicadorCompletitud(valor: puesto.completitud),
      ],
    );

    final izquierda = <Widget>[
      SeccionCard(
        titulo: 'Misión',
        icono: Icons.flag_outlined,
        child: mof != null && mof.tieneMision
            ? Text(mof.mision!)
            : const TextoSinRegistrar(),
      ),
      SeccionCard(
        titulo: 'Funciones principales',
        icono: Icons.checklist,
        child: ListaNumerada(items: mof?.funcionesPrincipales ?? const []),
      ),
      SeccionCard(
        titulo: 'Responsabilidades',
        icono: Icons.assignment_turned_in_outlined,
        child: ListaNumerada(items: mof?.responsabilidades ?? const [], vinetas: true),
      ),
    ];

    final derecha = <Widget>[
      SeccionCard(
        titulo: 'Competencias blandas',
        icono: Icons.psychology_outlined,
        child: (mof?.competenciasBlandas ?? const []).isEmpty
            ? const TextoSinRegistrar()
            : Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in mof!.competenciasBlandas) Chip(label: Text(c)),
                ],
              ),
      ),
      SeccionCard(
        titulo: 'Requisitos',
        icono: Icons.school_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Mínimos', style: tema.textTheme.labelLarge),
            const SizedBox(height: 6),
            ListaNumerada(items: mof?.requisitosMinimos ?? const [], vinetas: true),
            const SizedBox(height: 12),
            Text('Deseables', style: tema.textTheme.labelLarge),
            const SizedBox(height: 6),
            ListaNumerada(items: mof?.requisitosDeseables ?? const [], vinetas: true),
          ],
        ),
      ),
      SeccionCard(
        titulo: 'Procesos MAPRO',
        icono: Icons.account_tree_outlined,
        child: puesto.procesos.isEmpty
            ? const TextoSinRegistrar(texto: 'Sin procesos vinculados')
            : Column(
                children: [
                  for (final p in puesto.procesos) _FilaProceso(proceso: p),
                ],
              ),
      ),
    ];

    return LayoutBuilder(
      builder: (context, restricciones) {
        final dosColumnas = restricciones.maxWidth >= 760;
        final contenido = <Widget>[
          encabezado,
          const SizedBox(height: 16),
          if (mof == null) ...[
            Card(
              color: tema.colorScheme.errorContainer,
              child: ListTile(
                leading: Icon(Icons.warning_amber_rounded,
                    color: tema.colorScheme.onErrorContainer),
                title: Text(
                  'Este puesto aún no tiene ficha MOF.',
                  style: TextStyle(color: tema.colorScheme.onErrorContainer),
                ),
                subtitle: Text(
                  'Usa "Editar" para completarla.',
                  style: TextStyle(color: tema.colorScheme.onErrorContainer),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (dosColumnas)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: ColumnaEspaciada(children: izquierda)),
                const SizedBox(width: 16),
                Expanded(child: ColumnaEspaciada(children: derecha)),
              ],
            )
          else
            ColumnaEspaciada(children: [...izquierda, ...derecha]),
          if (mof != null && mof.version != null) ...[
            const SizedBox(height: 16),
            Text(
              'Ficha MOF versión ${mof.version} · '
              'actualizada el ${formatearFechaHora(mof.actualizadoEn)}',
              style: tema.textTheme.bodySmall
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
          ],
        ];
        const relleno = EdgeInsets.fromLTRB(16, 16, 16, 32);
        if (!desplazable) {
          return Padding(
            padding: relleno,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: contenido),
          );
        }
        return ListView(padding: relleno, children: contenido);
      },
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, size: 18, color: cs.onSurfaceVariant),
        const SizedBox(width: 4),
        Flexible(child: Text(texto)),
      ],
    );
  }
}

class _FilaProceso extends StatelessWidget {
  const _FilaProceso({required this.proceso});

  final ProcesoVinculado proceso;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final responsable = proceso.rol == RolProceso.responsable;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(proceso.nombre),
                Text(
                  proceso.codigo,
                  style: tema.textTheme.bodySmall
                      ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: responsable
                  ? tema.colorScheme.tertiaryContainer
                  : tema.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(proceso.rol.etiqueta, style: tema.textTheme.labelMedium),
          ),
        ],
      ),
    );
  }
}
