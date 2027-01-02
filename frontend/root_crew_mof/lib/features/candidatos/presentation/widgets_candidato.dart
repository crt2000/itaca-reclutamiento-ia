import 'package:flutter/material.dart';

import '../domain/candidato.dart';

/// Colores según el resultado: verde = cumple, ámbar = en parte, rojo = no cumple.
({Color fondo, Color texto, Color icono, IconData simbolo}) estiloResultado(
  BuildContext context,
  ResultadoCriterio r,
) {
  final cs = Theme.of(context).colorScheme;
  return switch (r) {
    ResultadoCriterio.cumple => (
        fondo: cs.primaryContainer,
        texto: cs.onPrimaryContainer,
        icono: cs.primary,
        simbolo: Icons.check_circle
      ),
    ResultadoCriterio.parcial => (
        fondo: cs.tertiaryContainer,
        texto: cs.onTertiaryContainer,
        icono: cs.tertiary,
        simbolo: Icons.adjust
      ),
    ResultadoCriterio.noCumple => (
        fondo: cs.errorContainer,
        texto: cs.onErrorContainer,
        icono: cs.error,
        simbolo: Icons.cancel
      ),
    ResultadoCriterio.sinEvidencia => (
        fondo: cs.surfaceContainerHighest,
        texto: cs.onSurfaceVariant,
        icono: cs.outline,
        simbolo: Icons.help_outline
      ),
  };
}

/// Círculo con el puntaje (0–100). Sin evaluación muestra "—".
class PuntajeCirculo extends StatelessWidget {
  const PuntajeCirculo({super.key, required this.puntaje, this.tamano = 48});

  final int? puntaje;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final p = puntaje;
    return SizedBox(
      width: tamano,
      height: tamano,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: p == null ? 0 : p / 100,
              strokeWidth: tamano / 10,
              backgroundColor: cs.surfaceContainerHighest,
            ),
          ),
          Text(
            p == null ? '—' : '$p',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: tamano * 0.32),
          ),
        ],
      ),
    );
  }
}

class DecisionChip extends StatelessWidget {
  const DecisionChip({super.key, required this.decision});

  final DecisionGdh decision;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (fondo, texto, icono) = switch (decision) {
      DecisionGdh.pendiente => (cs.secondaryContainer, cs.onSecondaryContainer, Icons.schedule),
      DecisionGdh.pasa => (cs.primaryContainer, cs.onPrimaryContainer, Icons.thumb_up_alt_outlined),
      DecisionGdh.noPasa => (cs.errorContainer, cs.onErrorContainer, Icons.thumb_down_alt_outlined),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 16, color: texto),
          const SizedBox(width: 6),
          // En pantallas angostas o con letra grande se recorta con "…".
          Flexible(
            child: Text(
              decision.etiqueta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(color: texto),
            ),
          ),
        ],
      ),
    );
  }
}

/// Un requisito con su resultado, puntos, explicación y evidencia.
class FilaCriterio extends StatelessWidget {
  const FilaCriterio({super.key, required this.criterio});

  final CriterioEvaluado criterio;

  static String _puntos(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final c = criterio;
    final estilo = estiloResultado(context, c.resultado);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: tema.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(estilo.simbolo, color: estilo.icono, size: 22),
              const SizedBox(width: 8),
              Expanded(child: Text(c.requisito, style: tema.textTheme.titleSmall)),
              const SizedBox(width: 8),
              Text(
                '${_puntos(c.puntos)} / ${_puntos(c.peso)} pts',
                style: tema.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: estilo.fondo,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  c.resultado.etiqueta,
                  style: tema.textTheme.labelSmall?.copyWith(color: estilo.texto),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(value: c.proporcion, minHeight: 6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(c.explicacion),
          if (c.evidencia != null && c.evidencia!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
              decoration: BoxDecoration(
                color: tema.colorScheme.surfaceContainerHighest,
                border: Border(left: BorderSide(color: tema.colorScheme.primary, width: 3)),
              ),
              child: Text(
                c.evidencia!,
                style: tema.textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
