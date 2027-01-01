import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/files/servicio_archivos.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/widgets/aviso.dart';
import '../../../core/widgets/chip_modo_ejemplo.dart';
import '../../candidatos/domain/candidato.dart';
import '../../candidatos/presentation/widgets_candidato.dart';
import '../../org_chart/presentation/widgets/comunes.dart';
import '../domain/informe_candidato.dart';
import '../domain/informes_repository.dart';

/// S9-4 · Informe por candidato: lectura clara para preparar la entrevista y
/// botón para descargarlo en PDF. Se abre desde el detalle del candidato (GDH)
/// y desde el panel del gerente (S9-3, Isabel).
class InformeCandidatoPage extends StatefulWidget {
  const InformeCandidatoPage({
    super.key,
    required this.repositorio,
    required this.candidatoId,
    required this.archivos,
    this.modoEjemplo = false,
  });

  final InformesRepository repositorio;
  final String candidatoId;
  final ServicioArchivos archivos;
  final bool modoEjemplo;

  @override
  State<InformeCandidatoPage> createState() => _InformeCandidatoPageState();
}

class _InformeCandidatoPageState extends State<InformeCandidatoPage> {
  late Future<InformeCandidato> _informe = widget.repositorio.obtener(widget.candidatoId);
  bool _descargando = false;

  void _recargar() => setState(() => _informe = widget.repositorio.obtener(widget.candidatoId));

  void _avisar(String texto) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));

  Future<void> _descargar(InformeCandidato i) async {
    setState(() => _descargando = true);
    try {
      final bytes = await widget.repositorio.descargarPdf(i.candidatoId);
      final guardado = await widget.archivos.guardar(
        nombre: i.nombreArchivoPdf,
        bytes: bytes,
        mimeType: 'application/pdf',
      );
      if (mounted && guardado) _avisar('Informe descargado: ${i.nombreArchivoPdf}');
    } on Object catch (e) {
      if (mounted) _avisar('No se pudo descargar el informe: $e');
    } finally {
      if (mounted) setState(() => _descargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<InformeCandidato>(
      future: _informe,
      builder: (context, s) {
        final i = s.data;
        final angosto = MediaQuery.sizeOf(context).width < Breakpoints.movil;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Informe del candidato'),
            actions: [if (widget.modoEjemplo) const ChipModoEjemplo()],
          ),
          bottomNavigationBar: i != null && angosto
              ? SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: _botonDescargar(i),
                  ),
                )
              : null,
          body: switch (s.connectionState) {
            ConnectionState.done when s.hasError =>
              ErrorVista(mensaje: _mensaje(s.error), onReintentar: _recargar),
            ConnectionState.done => _contenido(i!, angosto: angosto),
            _ => const Center(child: CircularProgressIndicator()),
          },
        );
      },
    );
  }

  String _mensaje(Object? e) {
    final t = '$e';
    return t.startsWith('Exception: ') ? t.substring(11) : t;
  }

  Widget _botonDescargar(InformeCandidato i) => FilledButton.icon(
        onPressed: _descargando ? null : () => _descargar(i),
        icon: _descargando
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.picture_as_pdf_outlined),
        label: const Text('Descargar PDF'),
      );

  Widget _contenido(InformeCandidato i, {required bool angosto}) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880),
        child: ListView(
          padding: EdgeInsets.all(angosto ? 12 : 24),
          children: [
            ColumnaEspaciada(
              espacio: 16,
              children: [
                _encabezado(i, angosto: angosto),
                for (final a in i.alertas)
                  Aviso(mensaje: a, icono: Icons.warning_amber_rounded, tono: TonoAviso.error),
                _resumen(i),
                _cumplimiento(i),
                _fortalezas(i),
                _aExplorar(i),
                _pie(i),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ Secciones

  Widget _encabezado(InformeCandidato i, {required bool angosto}) {
    final tema = Theme.of(context);
    final secundario = tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    final datos = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(i.nombreCompleto, style: tema.textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text('${i.puesto} · ${i.codigo}', style: secundario),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [NivelChip(nivel: i.nivel), DecisionChip(decision: i.decision)],
        ),
      ],
    );
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: tema.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: tema.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PuntajeCirculo(puntaje: i.puntaje, tamano: angosto ? 64 : 80),
            const SizedBox(width: 18),
            Expanded(child: datos),
            if (!angosto) ...[const SizedBox(width: 12), _botonDescargar(i)],
          ],
        ),
      ),
    );
  }

  Widget _resumen(InformeCandidato i) {
    final tema = Theme.of(context);
    return SeccionCard(
      titulo: 'Nivel de correspondencia',
      icono: Icons.insights_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${i.nivel.etiqueta} · ${i.puntaje} de 100', style: tema.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(i.nivel.descripcion),
          if (i.resumen != null && i.resumen!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(i.resumen!, style: tema.textTheme.bodyLarge),
          ],
        ],
      ),
    );
  }

  Widget _cumplimiento(InformeCandidato i) {
    final minimosTexto = '${i.minimosCumplidos} de ${i.minimos.length}';
    return SeccionCard(
      titulo: 'Cumplimiento del perfil',
      icono: Icons.fact_check_outlined,
      subtitulo: 'Mínimos cumplidos: $minimosTexto · '
          'Deseables: ${_n(i.puntosDeseables)} de ${_n(i.pesoDeseables)} pts',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var k = 0; k < i.cumplimiento.length; k++) ...[
            if (k > 0) const Divider(height: 18),
            _FilaCumplimiento(criterio: i.cumplimiento[k]),
          ],
        ],
      ),
    );
  }

  Widget _fortalezas(InformeCandidato i) {
    final tema = Theme.of(context);
    return SeccionCard(
      titulo: 'Fortalezas',
      icono: Icons.thumb_up_alt_outlined,
      subtitulo: 'Lo que el CV y sus respuestas demuestran.',
      child: i.fortalezas.isEmpty
          ? const Text('No se identificaron fortalezas claras en el CV.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final f in i.fortalezas)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.check_circle, size: 20, color: tema.colorScheme.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(f.titulo, style: tema.textTheme.titleSmall),
                              const SizedBox(height: 2),
                              Text(f.detalle),
                              if (f.evidencia != null) ...[
                                const SizedBox(height: 6),
                                _Cita(texto: f.evidencia!),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _aExplorar(InformeCandidato i) {
    final tema = Theme.of(context);
    return SeccionCard(
      titulo: 'Aspectos a explorar en la entrevista',
      icono: Icons.record_voice_over_outlined,
      subtitulo: 'Puntos por confirmar, con una pregunta sugerida para cada uno.',
      child: i.aspectosAExplorar.isEmpty
          ? const Text('Nada pendiente: el CV sustenta todos los requisitos.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var k = 0; k < i.aspectosAExplorar.length; k++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 12,
                          backgroundColor: tema.colorScheme.secondaryContainer,
                          foregroundColor: tema.colorScheme.onSecondaryContainer,
                          child: Text('${k + 1}', style: tema.textTheme.labelMedium),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: _Aspecto(aspecto: i.aspectosAExplorar[k])),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _pie(InformeCandidato i) {
    final tema = Theme.of(context);
    final traza = [
      if (i.rubricaVersion != null) 'rúbrica ${i.rubricaVersion}',
      if (i.modelo != null) 'modelo ${i.modelo}',
    ].join(' · ');
    return Text(
      'Generado el ${formatearFechaHora(i.generadoEn)}${traza.isEmpty ? '' : ' · $traza'}. '
      'La IA ordena y explica; la decisión es de GDH y del gerente. '
      'Contiene datos personales: úsalo solo para este proceso (Ley N.º 29733).',
      style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
    );
  }
}

String _n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// Etiqueta del nivel: verde alto, ámbar medio, rojo bajo.
class NivelChip extends StatelessWidget {
  const NivelChip({super.key, required this.nivel});

  final NivelCorrespondencia nivel;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (fondo, texto, icono) = switch (nivel) {
      NivelCorrespondencia.alto => (cs.primaryContainer, cs.onPrimaryContainer, Icons.verified_outlined),
      NivelCorrespondencia.medio => (cs.tertiaryContainer, cs.onTertiaryContainer, Icons.adjust),
      NivelCorrespondencia.bajo => (cs.errorContainer, cs.onErrorContainer, Icons.trending_down),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 16, color: texto),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              nivel.etiqueta,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: texto, fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilaCumplimiento extends StatelessWidget {
  const _FilaCumplimiento({required this.criterio});

  final CriterioEvaluado criterio;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final c = criterio;
    final e = estiloResultado(context, c.resultado);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(e.simbolo, color: e.icono, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.requisito, style: tema.textTheme.titleSmall),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: e.fondo, borderRadius: BorderRadius.circular(6)),
                    child: Text(c.resultado.etiqueta,
                        style: tema.textTheme.labelSmall?.copyWith(color: e.texto)),
                  ),
                  Text(
                    '${c.tipo == TipoCriterio.minimo ? 'Mínimo' : 'Deseable'} · '
                    '${_n(c.puntos)} / ${_n(c.peso)} pts',
                    style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Cita extends StatelessWidget {
  const _Cita({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        border: Border(left: BorderSide(color: tema.colorScheme.outline, width: 3)),
      ),
      child: Text(
        texto,
        style: tema.textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic),
      ),
    );
  }
}

class _Aspecto extends StatelessWidget {
  const _Aspecto({required this.aspecto});

  final AspectoAExplorar aspecto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final a = aspecto;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(a.tema, style: tema.textTheme.titleSmall),
        const SizedBox(height: 2),
        Text(a.motivo),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
          decoration: BoxDecoration(
            color: tema.colorScheme.secondaryContainer.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Pregunta sugerida', style: tema.textTheme.labelMedium),
                    const SizedBox(height: 2),
                    Text(a.preguntaSugerida),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Copiar pregunta',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.copy, size: 18),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: a.preguntaSugerida));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(const SnackBar(content: Text('Pregunta copiada.')));
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
