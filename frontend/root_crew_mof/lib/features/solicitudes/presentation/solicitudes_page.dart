import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/utils/formato.dart';
import '../../../core/widgets/aviso.dart';
import '../../../core/widgets/chip_modo_ejemplo.dart';
import '../../../core/widgets/dialogo_formulario.dart';
import '../../org_chart/presentation/widgets/comunes.dart';
import '../data/solicitudes_repository.dart';
import '../domain/solicitud.dart';

/// Solicitudes de personal.
///  - GDH: bandeja para aprobar u observar (el comentario es obligatorio al observar).
///  - Gerente: estado de sus solicitudes y lo que GDH le comentó.
class SolicitudesPage extends StatefulWidget {
  const SolicitudesPage({
    super.key,
    required this.repositorio,
    required this.puedeRevisar,
    this.modoEjemplo = false,
  });

  final SolicitudesRepository repositorio;

  /// true para GDH: ve la bandeja de su empresa y puede aprobar u observar.
  final bool puedeRevisar;
  final bool modoEjemplo;

  @override
  State<SolicitudesPage> createState() => _SolicitudesPageState();
}

class _SolicitudesPageState extends State<SolicitudesPage> {
  static const _filtros = [
    EstadoSolicitud.enviada,
    EstadoSolicitud.observada,
    EstadoSolicitud.aprobada,
  ];

  late EstadoSolicitud? _estado =
      widget.puedeRevisar ? EstadoSolicitud.enviada : null;
  List<Solicitud> _items = const [];
  int _total = 0;
  bool _cargando = true;
  String? _error;
  int _solicitud = 0;

  /// Solicitudes con una revisión en curso (se bloquean sus botones).
  final Set<String> _guardando = {};

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final n = ++_solicitud;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final r = await widget.repositorio.listar(estado: _estado);
      if (!mounted || n != _solicitud) return;
      setState(() {
        _items = r.items;
        _total = r.total;
        _cargando = false;
      });
    } on Object catch (e) {
      if (!mounted || n != _solicitud) return;
      setState(() {
        _error = e is ApiException && e.codigo == 404
            ? 'El servidor todavía no tiene el módulo de solicitudes.'
            : mensajeParaUsuario(e);
        _cargando = false;
      });
    }
  }

  static String _etiquetaFiltro(EstadoSolicitud? e) => switch (e) {
        null => 'Todas',
        EstadoSolicitud.observada => 'Observadas',
        EstadoSolicitud.aprobada => 'Aprobadas',
        _ => e.etiqueta,
      };

  void _filtrar(EstadoSolicitud? estado) {
    if (estado == _estado) return;
    setState(() => _estado = estado);
    _cargar();
  }

  void _avisar(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  /// Actualiza la solicitud revisada; si ya no corresponde al filtro, la quita.
  void _reemplazar(Solicitud s) {
    setState(() {
      final i = _items.indexWhere((x) => x.id == s.id);
      if (i < 0) return;
      _items = [..._items];
      if (_estado != null && s.estado != _estado) {
        _items.removeAt(i);
        _total = _total > 0 ? _total - 1 : 0;
      } else {
        _items[i] = s;
      }
    });
  }

  // ------------------------------------------------------------ Acciones

  Future<void> _revisar(Solicitud s, {required bool aprobar}) async {
    final comentario = TextEditingController();
    final resultado = await mostrarDialogoFormulario<Solicitud>(
      context,
      titulo: aprobar ? '¿Aprobar la solicitud?' : 'Observar la solicitud',
      icono: aprobar ? Icons.check_circle_outline : Icons.rate_review_outlined,
      textoGuardar: aprobar ? 'Aprobar' : 'Enviar observación',
      descripcion: aprobar
          ? '${s.puestoNombre} · ${plural(s.cantidad, 'vacante')}. '
              'Con la aprobación se prepara el borrador de la convocatoria.'
          : 'La solicitud vuelve a ${s.solicitanteNombre} con tu comentario para que la corrija.',
      campos: (_, guardando) => [
        TextFormField(
          controller: comentario,
          enabled: !guardando,
          autofocus: !aprobar,
          minLines: 3,
          maxLines: 6,
          maxLength: 1000,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText:
                aprobar ? 'Comentario (opcional)' : 'Qué debe corregir *',
            hintText: aprobar
                ? null
                : 'Ej.: Falta la fecha de ingreso o el MOF está incompleto.',
            alignLabelWithHint: true,
            border: const OutlineInputBorder(),
          ),
          validator: aprobar
              ? null
              : (v) {
                  final t = v?.trim() ?? '';
                  if (t.isEmpty)
                    return 'El comentario es obligatorio al observar.';
                  if (t.length < 5)
                    return 'Explica un poco más (mínimo 5 caracteres).';
                  return null;
                },
        ),
      ],
      controladores: [comentario],
      guardar: () {
        setState(() => _guardando.add(s.id));
        final accion = aprobar
            ? widget.repositorio.aprobar(s.id, comentario: comentario.text)
            : widget.repositorio.observar(s.id, comentario: comentario.text);
        return accion.whenComplete(() {
          if (mounted) setState(() => _guardando.remove(s.id));
        });
      },
    );
    if (resultado == null || !mounted) return;
    _reemplazar(resultado);
    _avisar(aprobar
        ? 'Solicitud de ${resultado.puestoNombre} aprobada.'
        : 'Observación enviada a ${resultado.solicitanteNombre}.');
  }

  // ------------------------------------------------------------ Vista

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Solicitudes de personal'),
        actions: [
          if (widget.modoEjemplo) const ChipModoEjemplo(),
          IconButton(
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh),
            onPressed: _cargando ? null : _cargar,
          ),
        ],
      ),
      body: Column(
        children: [
          _Centrado(
            // Ocupa todo el ancho para que los filtros queden alineados con las tarjetas.
            child: SizedBox(
              width: double.infinity,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final e in [..._filtros, null])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(_etiquetaFiltro(e)),
                          selected: _estado == e,
                          onSelected: (_) => _filtrar(e),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(child: _contenido()),
        ],
      ),
    );
  }

  Widget _contenido() {
    if (_cargando && _items.isEmpty)
      return const Center(child: CircularProgressIndicator());
    if (_error != null)
      return ErrorVista(mensaje: _error!, onReintentar: _cargar);
    if (_items.isEmpty) {
      return VistaVacia(
        icono: Icons.inbox_outlined,
        mensaje: widget.puedeRevisar && _estado == EstadoSolicitud.enviada
            ? 'No hay solicitudes por revisar.'
            : 'No hay solicitudes con este filtro.',
      );
    }
    final tema = Theme.of(context);
    return RefreshIndicator(
      onRefresh: _cargar,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        itemCount: _items.length + 1,
        itemBuilder: (_, i) {
          if (i == 0) {
            return _Centrado(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  widget.puedeRevisar && _estado == EstadoSolicitud.enviada
                      ? '${plural(_total, 'solicitud', 'solicitudes')} por revisar · '
                          'la más antigua primero'
                      : plural(_total, 'solicitud', 'solicitudes'),
                  style: tema.textTheme.labelLarge,
                ),
              ),
            );
          }
          final s = _items[i - 1];
          return _Centrado(
            child: _TarjetaSolicitud(
              solicitud: s,
              puedeRevisar: widget.puedeRevisar && s.porRevisar,
              guardando: _guardando.contains(s.id),
              onAprobar: () => _revisar(s, aprobar: true),
              onObservar: () => _revisar(s, aprobar: false),
            ),
          );
        },
      ),
    );
  }
}

class _Centrado extends StatelessWidget {
  const _Centrado({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880), child: child),
      );
}

class _TarjetaSolicitud extends StatelessWidget {
  const _TarjetaSolicitud({
    required this.solicitud,
    required this.puedeRevisar,
    required this.guardando,
    required this.onAprobar,
    required this.onObservar,
  });

  final Solicitud solicitud;
  final bool puedeRevisar;
  final bool guardando;
  final VoidCallback onAprobar;
  final VoidCallback onObservar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final s = solicitud;
    final secundario =
        tema.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.puestoNombre, style: tema.textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (s.unidadNombre != null) s.unidadNombre!,
                          plural(s.cantidad, 'vacante'),
                          if (s.fechaRequerida != null)
                            'para el ${formatearFecha(s.fechaRequerida)}',
                        ].join(' · '),
                        style: secundario,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _EstadoSolicitudChip(estado: s.estado),
              ],
            ),
            const SizedBox(height: 12),
            Text(s.motivo, style: tema.textTheme.bodyMedium),
            const SizedBox(height: 8),
            Text(
              'Pedida por ${s.solicitanteNombre} · ${formatearFechaHora(s.creada)}'
              '${s.perfilVersion == null ? '' : ' · perfil v${s.perfilVersion}'}',
              style: secundario,
            ),
            if (s.comentarioGdh != null) ...[
              const SizedBox(height: 12),
              Aviso(
                mensaje: 'GDH: ${s.comentarioGdh}',
                icono: s.estado == EstadoSolicitud.observada
                    ? Icons.rate_review_outlined
                    : Icons.chat_bubble_outline,
                tono: s.estado == EstadoSolicitud.observada
                    ? TonoAviso.error
                    : TonoAviso.info,
              ),
            ],
            if (puedeRevisar) ...[
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: guardando ? null : onObservar,
                    icon: const Icon(Icons.rate_review_outlined, size: 18),
                    label: const Text('Observar'),
                  ),
                  FilledButton.icon(
                    onPressed: guardando ? null : onAprobar,
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Aprobar'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EstadoSolicitudChip extends StatelessWidget {
  const _EstadoSolicitudChip({required this.estado});

  final EstadoSolicitud estado;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (fondo, texto) = switch (estado) {
      EstadoSolicitud.enviada => (cs.tertiaryContainer, cs.onTertiaryContainer),
      EstadoSolicitud.aprobada => (cs.primaryContainer, cs.onPrimaryContainer),
      EstadoSolicitud.observada => (cs.errorContainer, cs.onErrorContainer),
      EstadoSolicitud.borrador || EstadoSolicitud.cancelada => (
          cs.surfaceContainerHighest,
          cs.onSurfaceVariant
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration:
          BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(12)),
      child: Text(
        estado.etiqueta,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: texto),
      ),
    );
  }
}
