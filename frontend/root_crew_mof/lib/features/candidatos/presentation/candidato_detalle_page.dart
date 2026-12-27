import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/files/servicio_archivos.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/widgets/aviso.dart';
import '../../../core/widgets/chip_modo_ejemplo.dart';
import '../../informes/domain/informes_repository.dart';
import '../../informes/presentation/informe_candidato_page.dart';
import '../../org_chart/presentation/widgets/comunes.dart';
import '../domain/candidato.dart';
import '../domain/candidatos_repository.dart';
import 'widgets_candidato.dart';

/// S8-4 · Detalle del candidato para GDH: CV, datos, respuestas y el porqué de
/// cada punto del puntaje. Solo lectura: la decisión "pasa / no pasa" se toma en
/// la bandeja de candidatos (S8-3, Isabel).
class CandidatoDetallePage extends StatefulWidget {
  const CandidatoDetallePage({
    super.key,
    required this.repositorio,
    required this.candidatoId,
    required this.archivos,
    this.modoEjemplo = false,
    this.informes,
  });

  final CandidatosRepository repositorio;
  final String candidatoId;
  final ServicioArchivos archivos;
  final bool modoEjemplo;

  /// S9-4: informe para la entrevista. null = sin botón "Ver informe".
  final InformesRepository? informes;

  @override
  State<CandidatoDetallePage> createState() => _CandidatoDetallePageState();
}

class _CandidatoDetallePageState extends State<CandidatoDetallePage> {
  late Future<Candidato> _candidato = widget.repositorio.obtener(widget.candidatoId);
  bool _descargando = false;

  void _recargar() =>
      setState(() => _candidato = widget.repositorio.obtener(widget.candidatoId));

  void _avisar(String texto) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));

  Future<void> _descargarCv(Candidato c) async {
    setState(() => _descargando = true);
    try {
      final bytes = await widget.repositorio.descargarCv(c.id);
      final guardado = await widget.archivos.guardar(
        nombre: c.cvNombre,
        bytes: bytes,
        mimeType: c.cvNombre.toLowerCase().endsWith('.pdf')
            ? 'application/pdf'
            : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      );
      if (mounted && guardado) _avisar('CV descargado: ${c.cvNombre}');
    } on Object catch (e) {
      if (mounted) _avisar('No se pudo descargar el CV: $e');
    } finally {
      if (mounted) setState(() => _descargando = false);
    }
  }

  void _verInforme(Candidato c) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => InformeCandidatoPage(
        repositorio: widget.informes!,
        candidatoId: c.id,
        archivos: widget.archivos,
        modoEjemplo: widget.modoEjemplo,
      ),
    ));
  }

  Future<void> _copiar(String texto, String que) async {
    await Clipboard.setData(ClipboardData(text: texto));
    if (mounted) _avisar('$que copiado.');
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Candidato>(
      future: _candidato,
      builder: (context, s) {
        final c = s.data;
        return Scaffold(
          appBar: AppBar(
            title: Text(c?.nombreCompleto ?? 'Candidato'),
            actions: [if (widget.modoEjemplo) const ChipModoEjemplo()],
          ),
          body: switch (s.connectionState) {
            ConnectionState.done when s.hasError =>
              ErrorVista(mensaje: '${s.error}', onReintentar: _recargar),
            ConnectionState.done => LayoutBuilder(
                builder: (context, r) => _contenido(c!, ancho: r.maxWidth >= Breakpoints.escritorio),
              ),
            _ => const Center(child: CircularProgressIndicator()),
          },
        );
      },
    );
  }

  Widget _contenido(Candidato c, {required bool ancho}) {
    final izquierda = [
      _encabezado(c),
      _puntaje(c),
      ..._desglose(c),
    ];
    final derecha = [
      _decision(c),
      _respuestas(c),
      _cv(c),
      _datos(c),
    ];
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1280),
        child: ListView(
          padding: EdgeInsets.all(ancho ? 24 : 12),
          children: [
            if (ancho)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 6, child: ColumnaEspaciada(espacio: 16, children: izquierda)),
                  const SizedBox(width: 16),
                  Expanded(flex: 5, child: ColumnaEspaciada(espacio: 16, children: derecha)),
                ],
              )
            else
              ColumnaEspaciada(children: [...izquierda, ...derecha]),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ Secciones

  Widget _encabezado(Candidato c) {
    final tema = Theme.of(context);
    final secundario = tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 28,
          backgroundColor: tema.colorScheme.primaryContainer,
          foregroundColor: tema.colorScheme.onPrimaryContainer,
          child: Text(c.iniciales, style: const TextStyle(fontSize: 20)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.nombreCompleto, style: tema.textTheme.titleLarge),
              const SizedBox(height: 2),
              Text('${c.puesto} · ${c.codigo}', style: secundario),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  DecisionChip(decision: c.decision),
                  if (c.postuladoEn != null)
                    Text('Postuló el ${formatearFechaHora(c.postuladoEn)}', style: secundario),
                  if (c.fuente != null) Text('Llegó por: ${c.fuente}', style: secundario),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _puntaje(Candidato c) {
    final tema = Theme.of(context);
    final e = c.evaluacion;
    if (e == null) {
      return const Aviso(
        mensaje: 'Este candidato todavía no tiene puntaje: el CV se está procesando.',
        icono: Icons.hourglass_top,
      );
    }
    final secundario = tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    return SeccionCard(
      titulo: 'Puntaje de la evaluación asistida',
      icono: Icons.insights_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PuntajeCirculo(puntaje: e.puntaje, tamano: 76),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${e.puntaje} de 100', style: tema.textTheme.headlineSmall),
                    const SizedBox(height: 4),
                    Text(
                      e.cumpleMinimos
                          ? 'Cumple todos los requisitos mínimos.'
                          : 'No cumple ${e.minimosNoCumplidos == 1 ? '1 requisito mínimo' : '${e.minimosNoCumplidos} requisitos mínimos'}.',
                      style: tema.textTheme.bodyMedium?.copyWith(
                        color: e.cumpleMinimos ? null : tema.colorScheme.error,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (e.resumen != null) ...[
            const SizedBox(height: 12),
            Text(e.resumen!),
          ],
          for (final a in e.alertas) ...[
            const SizedBox(height: 10),
            Aviso(mensaje: a, icono: Icons.warning_amber_rounded, tono: TonoAviso.error),
          ],
          const SizedBox(height: 12),
          Text(
            'El puntaje es la suma de los puntos de cada requisito. La IA ordena y explica; '
            'ningún candidato se descarta sin la revisión de GDH.',
            style: secundario,
          ),
          if (e.rubricaVersion != null || e.modelo != null) ...[
            const SizedBox(height: 4),
            Text(
              [
                if (e.rubricaVersion != null) 'Rúbrica ${e.rubricaVersion}',
                if (e.modelo != null) 'Modelo ${e.modelo}',
                if (e.evaluadaEn != null) 'evaluado el ${formatearFechaHora(e.evaluadaEn)}',
              ].join(' · '),
              style: secundario,
            ),
          ],
          if (widget.informes != null) ...[
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonalIcon(
                onPressed: () => _verInforme(c),
                icon: const Icon(Icons.description_outlined),
                label: const Text('Ver informe'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _desglose(Candidato c) {
    final e = c.evaluacion;
    if (e == null || e.criterios.isEmpty) return const [];
    Widget seccion(String titulo, String subtitulo, IconData icono, List<CriterioEvaluado> items) =>
        SeccionCard(
          titulo: titulo,
          subtitulo: subtitulo,
          icono: icono,
          child: ColumnaEspaciada(
            espacio: 10,
            children: [for (final cr in items) FilaCriterio(criterio: cr)],
          ),
        );
    return [
      if (e.minimos.isNotEmpty)
        seccion('Requisitos mínimos', 'Cumple o no cumple, con la evidencia del CV.',
            Icons.rule, e.minimos),
      if (e.deseables.isNotEmpty)
        seccion('Requisitos deseables', 'Suman puntos según el peso que definió GDH.',
            Icons.star_outline, e.deseables),
    ];
  }

  Widget _decision(Candidato c) {
    final tema = Theme.of(context);
    return SeccionCard(
      titulo: 'Decisión de GDH',
      icono: Icons.how_to_reg_outlined,
      child: c.decision == DecisionGdh.pendiente
          ? Text(
              'Pendiente. GDH marca "pasa" o "no pasa", con comentario, desde la bandeja de '
              'candidatos de la convocatoria.',
              style: tema.textTheme.bodyMedium,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DecisionChip(decision: c.decision),
                if (c.comentarioDecision != null) ...[
                  const SizedBox(height: 8),
                  Text('"${c.comentarioDecision}"'),
                ],
                if (c.decididoPor != null || c.decididoEn != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (c.decididoPor != null) c.decididoPor!,
                      if (c.decididoEn != null) formatearFechaHora(c.decididoEn),
                    ].join(' · '),
                    style: tema.textTheme.bodySmall,
                  ),
                ],
              ],
            ),
    );
  }

  Widget _respuestas(Candidato c) {
    final tema = Theme.of(context);
    return SeccionCard(
      titulo: 'Respuestas a las preguntas del puesto',
      icono: Icons.quiz_outlined,
      child: c.respuestas.isEmpty
          ? const TextoSinRegistrar(texto: 'Sin preguntas para este puesto.')
          : ColumnaEspaciada(
              espacio: 10,
              children: [
                for (final r in c.respuestas)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.pregunta,
                          style: tema.textTheme.bodySmall
                              ?.copyWith(color: tema.colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 2),
                      SelectableText(r.respuesta, style: tema.textTheme.bodyMedium),
                    ],
                  ),
              ],
            ),
    );
  }

  Widget _cv(Candidato c) {
    final tema = Theme.of(context);
    final cv = c.cv;
    final tamano = c.cvTamanoBytes;
    return SeccionCard(
      titulo: 'CV',
      icono: Icons.description_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.insert_drive_file_outlined),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tamano == null ? c.cvNombre : '${c.cvNombre} · ${(tamano / 1024).ceil()} KB',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                onPressed: _descargando ? null : () => _descargarCv(c),
                icon: _descargando
                    ? const SizedBox(
                        width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.download, size: 18),
                label: const Text('Descargar'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (cv == null || cv.vacio)
            const TextoSinRegistrar(texto: 'El CV todavía no se convirtió a datos.')
          else ...[
            if (cv.experiencia.isNotEmpty) ...[
              Text('Experiencia', style: tema.textTheme.labelLarge),
              const SizedBox(height: 6),
              for (final x in cv.experiencia)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${x.cargo} · ${x.empresa}', style: tema.textTheme.bodyMedium),
                      if (x.periodo != null) Text(x.periodo!, style: tema.textTheme.bodySmall),
                      if (x.descripcion != null) Text(x.descripcion!, style: tema.textTheme.bodySmall),
                    ],
                  ),
                ),
            ],
            if (cv.formacion.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('Formación', style: tema.textTheme.labelLarge),
              const SizedBox(height: 6),
              for (final f in cv.formacion)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    [f.titulo, f.institucion, if (f.periodo != null) f.periodo!].join(' · '),
                  ),
                ),
            ],
            if (cv.conocimientos.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('Conocimientos', style: tema.textTheme.labelLarge),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [for (final k in cv.conocimientos) Chip(label: Text(k))],
              ),
            ],
            if (cv.idiomas.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text('Idiomas: ${cv.idiomas.join(', ')}', style: tema.textTheme.bodySmall),
            ],
          ],
        ],
      ),
    );
  }

  Widget _datos(Candidato c) {
    Widget fila(IconData icono, String texto, {String? copiar}) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              Icon(icono, size: 18),
              const SizedBox(width: 8),
              Expanded(child: SelectableText(texto)),
              if (copiar != null)
                IconButton(
                  tooltip: 'Copiar $copiar',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.copy, size: 16),
                  onPressed: () => _copiar(texto, copiar),
                ),
            ],
          ),
        );
    return SeccionCard(
      titulo: 'Datos del postulante',
      icono: Icons.contact_mail_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          fila(Icons.mail_outline, c.email, copiar: 'Correo'),
          fila(Icons.phone_outlined, c.telefono, copiar: 'Celular'),
          fila(Icons.badge_outlined, '${c.tipoDocumento} ${c.numeroDocumento}'),
          if (c.ciudad != null) fila(Icons.place_outlined, c.ciudad!),
          if (c.consentimientoVersion != null)
            fila(Icons.verified_user_outlined,
                'Aceptó el tratamiento de datos (versión ${c.consentimientoVersion})'),
        ],
      ),
    );
  }
}
