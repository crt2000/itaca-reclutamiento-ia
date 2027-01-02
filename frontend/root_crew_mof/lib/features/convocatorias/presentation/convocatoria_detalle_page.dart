import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/utils/formato.dart';
import '../../../core/widgets/aviso.dart';
import '../../../core/widgets/chip_modo_ejemplo.dart';
import '../../../core/widgets/dialogo_formulario.dart';
import '../domain/convocatoria.dart';
import '../domain/convocatorias_repository.dart';
import 'estado_convocatoria_chip.dart';

/// Detalle de una convocatoria: textos por canal, copiar y acciones de GDH.
/// Los textos son texto plano: se muestran tal cual, nunca como HTML.
class ConvocatoriaDetallePage extends StatefulWidget {
  const ConvocatoriaDetallePage({
    super.key,
    required this.repositorio,
    required this.convocatoria,
    required this.puedeGestionar,
    required this.alCambiar,
    this.modoEjemplo = false,
    this.alVerPostulantes,
  });

  final ConvocatoriasRepository repositorio;
  final Convocatoria convocatoria;
  final bool puedeGestionar;

  /// Avisa a la lista que esta convocatoria cambió.
  final void Function(Convocatoria) alCambiar;
  final bool modoEjemplo;

  /// S8-4 (Dayana): abre los postulantes (solo en convocatorias publicadas).
  final void Function(BuildContext context, Convocatoria convocatoria)? alVerPostulantes;

  @override
  State<ConvocatoriaDetallePage> createState() => _ConvocatoriaDetallePageState();
}

class _ConvocatoriaDetallePageState extends State<ConvocatoriaDetallePage> {
  late Convocatoria _c = widget.convocatoria;
  bool _ocupado = false;

  void _avisar(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  void _actualizar(Convocatoria nueva, String mensaje) {
    setState(() => _c = nueva);
    widget.alCambiar(nueva);
    _avisar(mensaje);
  }

  Future<void> _copiar(String texto, String canal) async {
    await Clipboard.setData(ClipboardData(text: texto));
    if (!mounted) return;
    _avisar('Texto para $canal copiado.');
  }

  /// Ejecuta una acción de la API y muestra el error del backend si falla.
  Future<void> _ejecutar(Future<Convocatoria> Function() accion, String exito) async {
    setState(() => _ocupado = true);
    try {
      final nueva = await accion();
      if (!mounted) return;
      setState(() => _ocupado = false);
      _actualizar(nueva, exito);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _ocupado = false);
      _avisar(mensajeParaUsuario(e));
    }
  }

  Future<bool> _confirmar({
    required String titulo,
    required String mensaje,
    required String textoConfirmar,
  }) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titulo),
        content: Text(mensaje),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true), child: Text(textoConfirmar)),
        ],
      ),
    );
    return r ?? false;
  }

  // ------------------------------------------------------------ Acciones

  Future<void> _editar() async {
    final c = _c;
    final titulo = TextEditingController(text: c.titulo);
    final redes = TextEditingController(text: c.textoRedes);
    final bolsa = TextEditingController(text: c.textoBolsa);
    String? validar(String? v, String campo, int min, int max) {
      final n = v?.trim().length ?? 0;
      if (n < min) return '$campo: mínimo $min caracteres.';
      if (n > max) return '$campo: máximo $max caracteres.';
      return null;
    }

    final nueva = await mostrarDialogoFormulario<Convocatoria>(
      context,
      titulo: 'Editar convocatoria',
      icono: Icons.edit_outlined,
      textoGuardar: 'Guardar cambios',
      campos: (_, guardando) => [
        TextFormField(
          controller: titulo,
          enabled: !guardando,
          maxLength: LimitesConvocatoria.tituloMax,
          decoration: const InputDecoration(labelText: 'Título *', border: OutlineInputBorder()),
          validator: (v) =>
              validar(v, 'El título', LimitesConvocatoria.tituloMin, LimitesConvocatoria.tituloMax),
        ),
        TextFormField(
          controller: redes,
          enabled: !guardando,
          minLines: 5,
          maxLines: 12,
          maxLength: LimitesConvocatoria.redesMax,
          decoration: const InputDecoration(
            labelText: 'Texto para redes *',
            alignLabelWithHint: true,
            border: OutlineInputBorder(),
          ),
          validator: (v) => validar(
              v, 'El texto para redes', LimitesConvocatoria.redesMin, LimitesConvocatoria.redesMax),
        ),
        TextFormField(
          controller: bolsa,
          enabled: !guardando,
          minLines: 6,
          maxLines: 14,
          maxLength: LimitesConvocatoria.bolsaMax,
          decoration: const InputDecoration(
            labelText: 'Texto para bolsa de trabajo *',
            alignLabelWithHint: true,
            border: OutlineInputBorder(),
          ),
          validator: (v) => validar(v, 'El texto para bolsa', LimitesConvocatoria.bolsaMin,
              LimitesConvocatoria.bolsaMax),
        ),
      ],
      controladores: [titulo, redes, bolsa],
      guardar: () async {
        final t = titulo.text.trim();
        final r = redes.text.trim();
        final b = bolsa.text.trim();
        // Solo se envía lo que cambió; si no cambió nada, no se llama a la API.
        if (t == c.titulo.trim() && r == c.textoRedes.trim() && b == c.textoBolsa.trim()) {
          return c;
        }
        return widget.repositorio.editar(
          c.id,
          titulo: t == c.titulo.trim() ? null : t,
          textoRedes: r == c.textoRedes.trim() ? null : r,
          textoBolsa: b == c.textoBolsa.trim() ? null : b,
        );
      },
    );
    if (nueva == null || !mounted) return;
    _actualizar(nueva, 'Cambios guardados.');
  }

  Future<void> _regenerar() async {
    final ok = await _confirmar(
      titulo: '¿Regenerar los textos?',
      mensaje: 'Se reemplazan los textos actuales, incluidos los cambios que hiciste.',
      textoConfirmar: 'Sí, regenerar',
    );
    if (!ok) return;
    await _ejecutar(() => widget.repositorio.regenerar(_c.id), 'Textos regenerados.');
  }

  Future<void> _enviarRevision() => _ejecutar(
        () => widget.repositorio.enviarRevision(_c.id),
        'Convocatoria enviada a revisión.',
      );

  Future<void> _devolver() async {
    final comentario = TextEditingController();
    final nueva = await mostrarDialogoFormulario<Convocatoria>(
      context,
      titulo: 'Devolver la convocatoria',
      icono: Icons.undo,
      textoGuardar: 'Devolver a borrador',
      descripcion: 'Vuelve a borrador con tu comentario para corregirla.',
      campos: (_, guardando) => [
        TextFormField(
          controller: comentario,
          enabled: !guardando,
          autofocus: true,
          minLines: 3,
          maxLines: 6,
          maxLength: 1000,
          decoration: const InputDecoration(
            labelText: 'Qué debe corregir *',
            alignLabelWithHint: true,
            border: OutlineInputBorder(),
          ),
          validator: (v) =>
              (v?.trim().isEmpty ?? true) ? 'El comentario es obligatorio al devolver.' : null,
        ),
      ],
      controladores: [comentario],
      guardar: () => widget.repositorio.devolver(_c.id, comentario: comentario.text),
    );
    if (nueva == null || !mounted) return;
    _actualizar(nueva, 'Convocatoria devuelta a borrador.');
  }

  Future<void> _publicar() async {
    final cambio = _c.perfilDesactualizado;
    final ok = await _confirmar(
      titulo: '¿Publicar la convocatoria?',
      mensaje: cambio
          ? 'El perfil del puesto cambió después de la solicitud. Confirma que revisaste el '
              'perfil actual. Una vez publicada, ya no se puede editar.'
          : 'Una vez publicada, ya no se puede editar.',
      textoConfirmar: cambio ? 'Revisé el perfil y publicar' : 'Sí, publicar',
    );
    if (!ok) return;
    await _ejecutar(
      () => widget.repositorio.publicar(_c.id, perfilRevisado: cambio),
      'Convocatoria publicada.',
    );
  }

  // ------------------------------------------------------------ Vista

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final c = _c;
    final secundario = tema.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant);
    return Scaffold(
      appBar: AppBar(
        title: Text(c.puestoNombre),
        actions: [if (widget.modoEjemplo) const ChipModoEjemplo()],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Text(c.titulo, style: tema.textTheme.titleLarge)),
                      const SizedBox(width: 12),
                      EstadoConvocatoriaChip(estado: c.estado),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      plural(c.cantidad, 'vacante'),
                      if (c.fechaRequerida != null)
                        'para el ${formatearFecha(c.fechaRequerida)}',
                      if (c.perfilVersion != null) 'perfil v${c.perfilVersion}',
                      if (c.generador != null) 'generada con ${c.generador}',
                      if (c.editado) 'editada por GDH',
                    ].join(' · '),
                    style: secundario,
                  ),
                  if (c.perfilDesactualizado && !c.publicada) ...[
                    const SizedBox(height: 12),
                    Aviso(
                      mensaje: 'El perfil del puesto cambió desde que se hizo la solicitud'
                          '${c.perfilVersion != null && c.perfilActualVersion != null ? ' (v${c.perfilVersion} → v${c.perfilActualVersion})' : ''}. '
                          'Revísalo antes de publicar.',
                      icono: Icons.warning_amber_rounded,
                      tono: TonoAviso.error,
                    ),
                  ],
                  if (c.comentarioRevision != null && c.estado == EstadoConvocatoria.borrador) ...[
                    const SizedBox(height: 12),
                    Aviso(
                      mensaje: 'Devuelta por GDH: ${c.comentarioRevision}',
                      icono: Icons.rate_review_outlined,
                    ),
                  ],
                  if (c.publicada) ...[
                    const SizedBox(height: 12),
                    Aviso(
                      mensaje: 'Publicada el ${formatearFechaHora(c.publicadaEn)}. '
                          'Ya no se puede editar.',
                      icono: Icons.check_circle_outline,
                      tono: TonoAviso.exito,
                    ),
                    if (widget.alVerPostulantes != null) ...[
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton.icon(
                          onPressed: () => widget.alVerPostulantes!(context, c),
                          icon: const Icon(Icons.people_alt_outlined, size: 18),
                          label: const Text('Ver postulantes'),
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: 16),
                  _TextoCanal(
                    titulo: 'Texto para redes',
                    texto: c.textoRedes,
                    onCopiar: () => _copiar(c.textoRedes, 'redes'),
                  ),
                  const SizedBox(height: 12),
                  _TextoCanal(
                    titulo: 'Texto para bolsa de trabajo',
                    texto: c.textoBolsa,
                    onCopiar: () => _copiar(c.textoBolsa, 'bolsa de trabajo'),
                  ),
                  const SizedBox(height: 16),
                  if (!widget.puedeGestionar)
                    Text('Solo consulta: GDH edita y publica las convocatorias.',
                        style: secundario)
                  else if (c.editable)
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _ocupado ? null : _editar,
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('Editar'),
                        ),
                        if (c.estado == EstadoConvocatoria.borrador) ...[
                          OutlinedButton.icon(
                            onPressed: _ocupado ? null : _regenerar,
                            icon: const Icon(Icons.autorenew, size: 18),
                            label: const Text('Regenerar'),
                          ),
                          FilledButton.icon(
                            onPressed: _ocupado ? null : _enviarRevision,
                            icon: const Icon(Icons.send_outlined, size: 18),
                            label: const Text('Enviar a revisión'),
                          ),
                        ],
                        if (c.estado == EstadoConvocatoria.enRevision) ...[
                          OutlinedButton.icon(
                            onPressed: _ocupado ? null : _devolver,
                            icon: const Icon(Icons.undo, size: 18),
                            label: const Text('Devolver'),
                          ),
                          FilledButton.icon(
                            onPressed: _ocupado ? null : _publicar,
                            icon: const Icon(Icons.campaign_outlined, size: 18),
                            label: const Text('Publicar'),
                          ),
                        ],
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TextoCanal extends StatelessWidget {
  const _TextoCanal({required this.titulo, required this.texto, required this.onCopiar});

  final String titulo;
  final String texto;
  final VoidCallback onCopiar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cs.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(titulo, style: tema.textTheme.titleSmall)),
                TextButton.icon(
                  onPressed: onCopiar,
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Copiar'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SelectableText(texto, style: tema.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}
