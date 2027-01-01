import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/files/servicio_archivos.dart';
import '../../../core/widgets/aviso.dart';
import '../../../core/widgets/chip_modo_ejemplo.dart';
import '../../org_chart/presentation/widgets/comunes.dart';
import '../domain/oferta_publica.dart';
import '../domain/postulacion.dart';
import '../domain/postulacion_repository.dart';
import '../domain/validaciones_postulacion.dart';
import 'confirmacion_page.dart';
import 'postulacion_controller.dart';
import 'widgets_portal.dart';

/// S7-3 · Postulación por pasos, pensada primero para celular:
/// 1. Tus datos  2. Tu CV  3. Preguntas del puesto  4. Confirmar y aceptar.
class PostularPage extends StatefulWidget {
  const PostularPage({
    super.key,
    required this.oferta,
    required this.repositorio,
    required this.archivos,
    this.fuente,
    this.alSeguirPostulacion,
    this.modoEjemplo = false,
  });

  final OfertaPublica oferta;
  final PostulacionRepository repositorio;
  final ServicioArchivos archivos;
  final String? fuente;
  final void Function(String? codigo)? alSeguirPostulacion;
  final bool modoEjemplo;

  @override
  State<PostularPage> createState() => _PostularPageState();
}

class _PostularPageState extends State<PostularPage> {
  late final PostulacionController _c = PostulacionController(
    oferta: widget.oferta,
    repositorio: widget.repositorio,
    fuente: widget.fuente,
  );

  // Los textos viven aquí para no perderse al cambiar de paso.
  final _nombres = TextEditingController();
  final _apellidos = TextEditingController();
  final _documento = TextEditingController();
  final _email = TextEditingController();
  final _telefono = TextEditingController();
  final _ciudad = TextEditingController();
  late final Map<String, TextEditingController> _respuestas = {
    for (final p in widget.oferta.preguntas)
      if (p.tipo == TipoPregunta.textoCorto || p.tipo == TipoPregunta.textoLargo)
        p.id: TextEditingController(),
  };
  final _scroll = ScrollController();

  @override
  void dispose() {
    for (final c in [_nombres, _apellidos, _documento, _email, _telefono, _ciudad, ..._respuestas.values]) {
      c.dispose();
    }
    _scroll.dispose();
    _c.dispose();
    super.dispose();
  }

  void _actualizarDatos() => _c.cambiarDatos(_c.datos.copyWith(
        nombres: _nombres.text,
        apellidos: _apellidos.text,
        numeroDocumento: _documento.text,
        email: _email.text,
        telefono: _telefono.text,
        ciudad: _ciudad.text,
      ));

  void _subir() {
    if (_scroll.hasClients) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
    }
  }

  void _siguiente() {
    FocusScope.of(context).unfocus();
    final avanzo = _c.siguiente();
    if (avanzo) _subir();
  }

  void _atras() {
    _c.atras();
    _subir();
  }

  Future<void> _elegirCv() async {
    final elegido = await widget.archivos.elegir(extensiones: extensionesCv);
    if (elegido == null || !mounted) return;
    _c.elegirCv(ArchivoCv(nombre: elegido.nombre, bytes: elegido.bytes));
  }

  /// Baja hasta el final para mostrar el aviso de error. El aviso aparece con
  /// animación y alarga la página mientras bajamos: se repite hasta llegar.
  void _bajar([int intentos = 3]) {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!_scroll.hasClients || !mounted) return;
      await _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
      if (!mounted || !_scroll.hasClients) return;
      final p = _scroll.position;
      if (intentos > 1 && p.pixels < p.maxScrollExtent - 1) _bajar(intentos - 1);
    });
  }

  Future<void> _enviar() async {
    FocusScope.of(context).unfocus();
    final pasoAntes = _c.indice;
    final r = await _c.enviar();
    if (!mounted) return;
    if (r == null) {
      // Si volvió a un paso anterior con errores, se ve desde arriba; si el
      // problema está en este paso (consentimiento o error del servidor), el
      // mensaje está abajo, junto a la casilla.
      _c.indice == pasoAntes ? _bajar() : _subir();
      return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
      builder: (_) => ConfirmacionPage(
        confirmacion: r,
        alSeguirPostulacion: widget.alSeguirPostulacion,
        modoEjemplo: widget.modoEjemplo,
      ),
    ));
  }

  bool get _hayAvance =>
      _nombres.text.isNotEmpty || _c.cv != null || _c.respuestas.isNotEmpty;

  Future<void> _salir() async {
    final salir = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Salir sin postular?'),
        content: const Text('Se perderá lo que llenaste.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Seguir postulando')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salir')),
        ],
      ),
    );
    if (salir == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) => PopScope(
        canPop: !_hayAvance || _c.enviando,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !_c.enviando) _salir();
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text('Postular · ${widget.oferta.puesto}'),
            actions: [if (widget.modoEjemplo) const ChipModoEjemplo()],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(4),
              child: LinearProgressIndicator(value: _c.progreso),
            ),
          ),
          body: MarcoPortal(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                Text(
                  'Paso ${_c.indice + 1} de ${_c.pasos.length}',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                ),
                const SizedBox(height: 2),
                Text(_c.paso.titulo, style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 16),
                ...(switch (_c.paso) {
                  PasoPostulacion.datos => _pasoDatos(),
                  PasoPostulacion.cv => _pasoCv(),
                  PasoPostulacion.preguntas => _pasoPreguntas(),
                  PasoPostulacion.confirmar => _pasoConfirmar(),
                }),
              ],
            ),
          ),
          bottomNavigationBar: _barra(),
        ),
      ),
    );
  }

  Widget _barra() {
    final cs = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(top: BorderSide(color: cs.outlineVariant)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: MarcoPortal(
            child: Row(
              children: [
                if (!_c.esPrimero)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                    onPressed: _c.enviando ? null : _atras,
                    child: const Text('Atrás'),
                  ),
                if (!_c.esPrimero) const SizedBox(width: 12),
                Expanded(
                  child: _c.esUltimo
                      ? FilledButton.icon(
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                          onPressed: _c.enviando ? null : _enviar,
                          icon: _c.enviando
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.send),
                          label: Text(_c.enviando ? 'Enviando…' : 'Enviar postulación'),
                        )
                      : FilledButton(
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                          onPressed: _siguiente,
                          child: const Text('Siguiente'),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _deco(String etiqueta, String campo, {String? hint, IconData? icono}) =>
      InputDecoration(
        labelText: etiqueta,
        hintText: hint,
        prefixIcon: icono == null ? null : Icon(icono),
        errorText: _c.errores[campo],
        errorMaxLines: 2,
        border: const OutlineInputBorder(),
      );

  // --------------------------------------------------------------- Paso 1

  List<Widget> _pasoDatos() => [
        TextField(
          controller: _nombres,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.givenName],
          decoration: _deco('Nombres *', CampoPostulante.nombres, icono: Icons.person_outline),
          onChanged: (_) => _actualizarDatos(),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _apellidos,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.familyName],
          decoration: _deco('Apellidos *', CampoPostulante.apellidos),
          onChanged: (_) => _actualizarDatos(),
        ),
        const SizedBox(height: 12),
        CampoDesplegable<TipoDocumento>(
          etiqueta: 'Tipo de documento',
          valor: _c.datos.tipoDocumento,
          opciones: [
            for (final t in TipoDocumento.values)
              DropdownMenuItem(value: t, child: Text(t.etiqueta)),
          ],
          onChanged: (t) {
            if (t == null) return;
            _c.cambiarDatos(_c.datos.copyWith(tipoDocumento: t));
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _documento,
          textInputAction: TextInputAction.next,
          keyboardType: _c.datos.tipoDocumento == TipoDocumento.dni
              ? TextInputType.number
              : TextInputType.text,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
            LengthLimitingTextInputFormatter(_c.datos.tipoDocumento.largoMaximo),
          ],
          decoration: _deco('Número de documento *', CampoPostulante.documento,
              icono: Icons.badge_outlined),
          onChanged: (_) => _actualizarDatos(),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autocorrect: false,
          autofillHints: const [AutofillHints.email],
          decoration: _deco('Correo *', CampoPostulante.email,
              hint: 'nombre@correo.com', icono: Icons.mail_outline),
          onChanged: (_) => _actualizarDatos(),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _telefono,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.telephoneNumber],
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s-]'))],
          decoration: _deco('Celular *', CampoPostulante.telefono,
              hint: '987654321', icono: Icons.phone_outlined),
          onChanged: (_) => _actualizarDatos(),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _ciudad,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          decoration: _deco('Ciudad (opcional)', 'ciudad', icono: Icons.place_outlined),
          onChanged: (_) => _actualizarDatos(),
          onSubmitted: (_) => _siguiente(),
        ),
      ];

  // --------------------------------------------------------------- Paso 2

  List<Widget> _pasoCv() {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final cv = _c.cv;
    final error = _c.errores[CampoPostulante.cv];
    return [
      Text(
        'Sube tu CV en PDF o Word (.docx), de hasta 5 MB.',
        style: tema.textTheme.bodyMedium,
      ),
      const SizedBox(height: 16),
      Material(
        color: cv != null && error == null ? cs.primaryContainer : cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _elegirCv,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: cv == null
                ? Column(
                    children: [
                      Icon(Icons.upload_file, size: 44, color: cs.primary),
                      const SizedBox(height: 8),
                      Text('Elegir archivo', style: tema.textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text('PDF o DOCX · máx. 5 MB', style: tema.textTheme.bodySmall),
                    ],
                  )
                : Row(
                    children: [
                      Icon(
                        error == null ? Icons.description : Icons.error_outline,
                        size: 36,
                        color: error == null ? cs.onPrimaryContainer : cs.error,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(cv.nombre,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: tema.textTheme.titleSmall),
                            Text(cv.tamanoLegible, style: tema.textTheme.bodySmall),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Quitar archivo',
                        onPressed: _c.quitarCv,
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
          ),
        ),
      ),
      if (cv != null) ...[
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _elegirCv,
            icon: const Icon(Icons.swap_horiz),
            label: const Text('Cambiar archivo'),
          ),
        ),
      ],
      if (error != null) ...[
        const SizedBox(height: 12),
        Aviso(mensaje: error, icono: Icons.error_outline, tono: TonoAviso.error),
      ],
      const SizedBox(height: 16),
      Text(
        'Consejo: un CV en PDF se ve igual en cualquier equipo.',
        style: tema.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
      ),
    ];
  }

  // --------------------------------------------------------------- Paso 3

  List<Widget> _pasoPreguntas() {
    final tema = Theme.of(context);
    final widgets = <Widget>[];
    for (final p in widget.oferta.preguntas) {
      final error = _c.errores[CampoPostulante.pregunta(p.id)];
      final valor = _c.respuestas[p.id];
      widgets.add(Text(
        '${p.texto}${p.obligatoria ? ' *' : ''}',
        style: tema.textTheme.titleSmall,
      ));
      widgets.add(const SizedBox(height: 8));
      switch (p.tipo) {
        case TipoPregunta.textoCorto:
        case TipoPregunta.textoLargo:
          final largo = p.tipo == TipoPregunta.textoLargo;
          widgets.add(TextField(
            controller: _respuestas[p.id],
            minLines: largo ? 3 : 1,
            maxLines: largo ? 6 : 1,
            maxLength: largo ? 1000 : 200,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              errorText: error,
              hintText: largo ? 'Escribe tu respuesta' : null,
            ),
            onChanged: (v) => _c.responder(p.id, v),
          ));
        case TipoPregunta.siNo:
        case TipoPregunta.opcionMultiple:
          final opciones = p.tipo == TipoPregunta.siNo
              ? const [('si', 'Sí'), ('no', 'No')]
              : [for (final o in p.opciones) (o, o)];
          widgets.add(Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (valorOpcion, etiqueta) in opciones)
                ChoiceChip(
                  label: Text(etiqueta),
                  selected: valor == valorOpcion,
                  onSelected: (_) => _c.responder(p.id, valorOpcion),
                ),
            ],
          ));
          if (error != null) {
            widgets.add(Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(error,
                  style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.error)),
            ));
          }
      }
      widgets.add(const SizedBox(height: 20));
    }
    return widgets;
  }

  // --------------------------------------------------------------- Paso 4

  List<Widget> _pasoConfirmar() {
    final tema = Theme.of(context);
    final d = _c.datos;
    final error = _c.errores[CampoPostulante.consentimiento];
    return [
      _Resumen(
        titulo: 'Tus datos',
        lineas: [
          '${d.nombres.trim()} ${d.apellidos.trim()}',
          '${d.tipoDocumento.etiqueta} ${d.numeroDocumento.trim()}',
          d.email.trim(),
          d.telefono.trim(),
          if (d.ciudad.trim().isNotEmpty) d.ciudad.trim(),
        ],
        onEditar: () => _c.irA(PasoPostulacion.datos),
      ),
      const SizedBox(height: 12),
      _Resumen(
        titulo: 'Tu CV',
        lineas: [if (_c.cv != null) '${_c.cv!.nombre} · ${_c.cv!.tamanoLegible}'],
        onEditar: () => _c.irA(PasoPostulacion.cv),
      ),
      if (widget.oferta.preguntas.isNotEmpty) ...[
        const SizedBox(height: 12),
        _Resumen(
          titulo: 'Preguntas',
          lineas: [
            for (final p in widget.oferta.preguntas)
              if ((_c.respuestas[p.id] ?? '').trim().isNotEmpty)
                '${p.texto}: ${_mostrar(_c.respuestas[p.id]!)}',
          ],
          onEditar: () => _c.irA(PasoPostulacion.preguntas),
        ),
      ],
      const SizedBox(height: 20),
      Text('Tratamiento de tus datos personales', style: tema.textTheme.titleSmall),
      const SizedBox(height: 8),
      Container(
        constraints: const BoxConstraints(maxHeight: 180),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: tema.colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(10),
        ),
        child: SingleChildScrollView(
          child: Text(widget.oferta.consentimiento.texto, style: tema.textTheme.bodySmall),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        'Versión ${widget.oferta.consentimiento.version}',
        style: tema.textTheme.labelSmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
      ),
      const SizedBox(height: 8),
      CheckboxListTile(
        value: _c.consentimiento,
        onChanged: _c.enviando ? null : (v) => _c.aceptarConsentimiento(v ?? false),
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: EdgeInsets.zero,
        title: const Text('Leí y acepto el tratamiento de mis datos personales *'),
        subtitle: error == null
            ? null
            : Text(error, style: TextStyle(color: tema.colorScheme.error)),
      ),
      if (_c.errorEnvio != null) ...[
        const SizedBox(height: 12),
        Aviso(mensaje: _c.errorEnvio!, icono: Icons.error_outline, tono: TonoAviso.error),
      ],
    ];
  }

  static String _mostrar(String r) => switch (r) { 'si' => 'Sí', 'no' => 'No', _ => r };
}

class _Resumen extends StatelessWidget {
  const _Resumen({required this.titulo, required this.lineas, required this.onEditar});

  final String titulo;
  final List<String> lineas;
  final VoidCallback onEditar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return SeccionCard(
      titulo: titulo,
      icono: Icons.check_circle_outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final l in lineas)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(l, maxLines: 3, overflow: TextOverflow.ellipsis),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: onEditar,
              child: Text('Editar', style: TextStyle(color: tema.colorScheme.primary)),
            ),
          ),
        ],
      ),
    );
  }
}
