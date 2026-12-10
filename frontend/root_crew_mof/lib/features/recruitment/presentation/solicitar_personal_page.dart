import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/layout/breakpoints.dart';
import '../../../core/widgets/chip_modo_ejemplo.dart';
import '../../org_chart/domain/entities/puesto.dart';
import '../../org_chart/domain/errors/org_exception.dart';
import '../../org_chart/domain/repositories/org_chart_repository.dart';
import '../../org_chart/presentation/widgets/comunes.dart';
import '../../org_chart/presentation/widgets/ficha_puesto_view.dart';
import '../domain/solicitud_personal.dart';
import '../domain/solicitudes_repository.dart';

/// S6-N3 · Pantalla "Solicitar personal" del Gerente de Unidad.
///
/// 1. Elige un puesto de su unidad (el backend solo le devuelve esos).
/// 2. Ve el perfil del puesto (MOF) en modo lectura.
/// 3. Completa motivo, cantidad y fecha, y envía la solicitud a GDH.
///
/// Edu (S6-N4) la abre desde el organigrama con [puestoInicialId] ya elegido.
/// Al enviar, devuelve la [SolicitudPersonal] creada con Navigator.pop.
class SolicitarPersonalPage extends StatefulWidget {
  const SolicitarPersonalPage({
    super.key,
    required this.puestos,
    required this.solicitudes,
    this.puestoInicialId,
    this.modoEjemplo = false,
    this.hoy,
  });

  /// Repositorio de puestos (el mismo de "Perfiles de puesto").
  final OrgChartRepository puestos;
  final SolicitudesRepository solicitudes;
  final int? puestoInicialId;
  final bool modoEjemplo;

  /// Fecha de "hoy" (solo para pruebas).
  final DateTime? hoy;

  @override
  State<SolicitarPersonalPage> createState() => _SolicitarPersonalPageState();
}

class _SolicitarPersonalPageState extends State<SolicitarPersonalPage> {
  bool _cargando = true;
  String? _errorCarga;
  List<PuestoResumen> _opciones = const [];

  int? _puestoId;
  PuestoDetalle? _perfil;
  bool _cargandoPerfil = false;
  String? _errorPerfil;
  int _solicitudPerfil = 0;

  final _motivo = TextEditingController();
  final _cantidad = TextEditingController(text: '1');
  DateTime? _fecha;

  bool _intentoEnviar = false;
  bool _enviando = false;
  String? _errorServidor;
  Map<String, String> _errores = const {};

  DateTime get _hoy => widget.hoy ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _motivo.dispose();
    _cantidad.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------- Datos

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _errorCarga = null;
    });
    try {
      final todos = await widget.puestos.listarTodosLosPuestos();
      if (!mounted) return;
      final activos = todos.where((p) => p.estado == EstadoPuesto.activo).toList()
        ..sort((a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()));
      setState(() {
        _opciones = activos;
        _cargando = false;
      });
      final inicial = widget.puestoInicialId;
      if (inicial != null && activos.any((p) => p.id == inicial)) {
        await _elegirPuesto(inicial);
      }
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _errorCarga = mensajeDeError(e);
        _cargando = false;
      });
    }
  }

  Future<void> _elegirPuesto(int? id) async {
    final solicitud = ++_solicitudPerfil;
    setState(() {
      _puestoId = id;
      _perfil = null;
      _errorPerfil = null;
      _cargandoPerfil = id != null;
    });
    _revalidar();
    if (id == null) return;
    try {
      final perfil = await widget.puestos.obtenerPuesto(id);
      if (!mounted || solicitud != _solicitudPerfil) return;
      setState(() {
        _perfil = perfil;
        _cargandoPerfil = false;
      });
      _revalidar();
    } on Object catch (e) {
      if (!mounted || solicitud != _solicitudPerfil) return;
      setState(() {
        _errorPerfil = mensajeDeError(e);
        _cargandoPerfil = false;
      });
    }
  }

  NuevaSolicitud _entrada() {
    final perfil = _perfil;
    return NuevaSolicitud(
      puestoId: _puestoId,
      motivo: _motivo.text,
      cantidad: int.tryParse(_cantidad.text.trim()),
      fechaRequerida: _fecha,
      perfilVersion: perfil?.mof?.version,
      puestoNombre: perfil?.nombre,
      areaNombre: perfil?.areaNombre,
      // Mientras carga el perfil no se marca error de MOF.
      puestoTieneMof: perfil == null || perfil.mof != null,
    );
  }

  void _revalidar() {
    if (_intentoEnviar) {
      setState(() => _errores = validarSolicitud(_entrada(), hoy: _hoy));
    }
  }

  Future<void> _enviar() async {
    final errores = validarSolicitud(_entrada(), hoy: _hoy);
    setState(() {
      _intentoEnviar = true;
      _errores = errores;
      _errorServidor = null;
    });
    if (errores.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Revisa los campos marcados en rojo.')),
      );
      return;
    }
    if (_cargandoPerfil) return;
    if (_perfil == null) {
      setState(() => _errorServidor = 'No se pudo cargar el perfil del puesto. Vuelve a elegirlo.');
      return;
    }
    setState(() => _enviando = true);
    try {
      final creada = await widget.solicitudes.enviar(_entrada());
      if (!mounted) return;
      Navigator.of(context).pop(creada);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _errorServidor = _mensaje(e);
      });
    }
  }

  /// Los errores de la API llegan como ApiException u OrgException: ambos
  /// tienen un mensaje legible en toString().
  static String _mensaje(Object e) =>
      e is Exception ? '$e'.replaceFirst('Exception: ', '') : 'Ocurrió un error inesperado.';

  Future<void> _elegirFecha() async {
    final hoy = DateTime(_hoy.year, _hoy.month, _hoy.day);
    final elegida = await showDatePicker(
      context: context,
      initialDate: _fecha ?? hoy.add(const Duration(days: 14)),
      firstDate: hoy,
      lastDate: hoy.add(const Duration(days: 365)),
      helpText: '¿Para cuándo necesitas a la persona?',
    );
    if (elegida == null || !mounted) return;
    setState(() => _fecha = elegida);
    _revalidar();
  }

  void _cambiarCantidad(int delta) {
    final actual = int.tryParse(_cantidad.text.trim()) ?? 0;
    final nueva = (actual + delta).clamp(1, maxCantidadSolicitud).toInt();
    setState(() => _cantidad.text = '$nueva');
    _revalidar();
  }

  // ------------------------------------------------------------ Pantalla

  @override
  Widget build(BuildContext context) {
    final Widget cuerpo;
    if (_cargando) {
      cuerpo = const Center(child: CircularProgressIndicator());
    } else if (_errorCarga != null) {
      cuerpo = ErrorVista(mensaje: _errorCarga!, onReintentar: _cargar);
    } else if (_opciones.isEmpty) {
      cuerpo = const VistaVacia(
        icono: Icons.badge_outlined,
        mensaje: 'No hay puestos activos en tu unidad para solicitar.',
      );
    } else {
      cuerpo = LayoutBuilder(
        builder: (context, c) => c.maxWidth >= Breakpoints.escritorio
            ? _escritorio()
            : _movil(),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Solicitar personal'),
        actions: [if (widget.modoEjemplo) const ChipModoEjemplo()],
      ),
      body: cuerpo,
      bottomNavigationBar:
          (_cargando || _errorCarga != null || _opciones.isEmpty) ? null : _barraAcciones(),
    );
  }

  /// Escritorio: formulario a la izquierda y perfil del puesto a la derecha.
  Widget _escritorio() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 460,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: _formulario(),
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(child: _panelPerfil(desplazable: true)),
      ],
    );
  }

  /// Celular: todo en una columna; el perfil se despliega bajo el puesto.
  Widget _movil() {
    final perfil = _puestoId == null
        ? null
        : Card(
            margin: EdgeInsets.zero,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              leading: const Icon(Icons.description_outlined),
              title: const Text('Perfil del puesto'),
              subtitle: const Text('Solo lectura'),
              children: [_panelPerfil(desplazable: false)],
            ),
          );
    final campos = _formulario();
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        campos.first, // selector de puesto
        if (perfil != null) ...[const SizedBox(height: 12), perfil],
        ...campos.skip(1),
      ],
    );
  }

  List<Widget> _formulario() {
    final tema = Theme.of(context);
    final fecha = _fecha;
    return [
      SeccionCard(
        titulo: 'Puesto',
        icono: Icons.badge_outlined,
        requerido: true,
        subtitulo: 'Solo aparecen los puestos activos de tu unidad.',
        child: CampoDesplegable<int>(
          etiqueta: 'Puesto que necesitas cubrir *',
          valor: _opciones.any((p) => p.id == _puestoId) ? _puestoId : null,
          error: _errores[CampoSolicitud.puesto],
          opciones: [
            for (final p in _opciones)
              DropdownMenuItem<int>(
                value: p.id,
                child: Text('${p.nombre} · ${p.areaNombre}', overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: _enviando ? null : _elegirPuesto,
        ),
      ),
      const SizedBox(height: 12),
      SeccionCard(
        titulo: 'Detalle de la solicitud',
        icono: Icons.edit_note,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _motivo,
              minLines: 3,
              maxLines: 6,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Motivo *',
                hintText: 'Ej. Reemplazo por renuncia, nueva plaza, campaña de temporada…',
                errorText: _errores[CampoSolicitud.motivo],
                border: const OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
              onChanged: (_) => _revalidar(),
            ),
            const SizedBox(height: 8),
            Text('Cantidad de personas *', style: tema.textTheme.labelLarge),
            const SizedBox(height: 6),
            Row(
              children: [
                IconButton.outlined(
                  tooltip: 'Una menos',
                  onPressed: _enviando ? null : () => _cambiarCantidad(-1),
                  icon: const Icon(Icons.remove),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 80,
                  child: TextField(
                    controller: _cantidad,
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(2),
                    ],
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (_) => _revalidar(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: 'Una más',
                  onPressed: _enviando ? null : () => _cambiarCantidad(1),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            if (_errores[CampoSolicitud.cantidad] != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _errores[CampoSolicitud.cantidad]!,
                  style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.error),
                ),
              ),
            const SizedBox(height: 16),
            InkWell(
              onTap: _enviando ? null : _elegirFecha,
              borderRadius: BorderRadius.circular(4),
              child: InputDecorator(
                isEmpty: fecha == null,
                decoration: InputDecoration(
                  labelText: 'Fecha requerida *',
                  hintText: 'Elegir fecha',
                  errorText: _errores[CampoSolicitud.fecha],
                  border: const OutlineInputBorder(),
                  suffixIcon: const Icon(Icons.calendar_month_outlined),
                ),
                child: fecha == null ? null : Text(_formatoFecha(fecha)),
              ),
            ),
          ],
        ),
      ),
      if (_errorServidor != null) ...[
        const SizedBox(height: 12),
        _AvisoError(mensaje: 'No se pudo enviar: $_errorServidor'),
      ],
      const SizedBox(height: 12),
      Text(
        'Al enviar, la solicitud pasa a GDH, que la aprueba u observa. '
        'El perfil del puesto se usa tal como está ahora.',
        style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
      ),
    ];
  }

  Widget _panelPerfil({required bool desplazable}) {
    if (_puestoId == null) {
      return const VistaVacia(
        icono: Icons.description_outlined,
        mensaje: 'Elige un puesto para ver su perfil (MOF).',
      );
    }
    if (_cargandoPerfil) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_errorPerfil != null) {
      return ErrorVista(mensaje: _errorPerfil!, onReintentar: () => _elegirPuesto(_puestoId));
    }
    final perfil = _perfil;
    if (perfil == null) return const SizedBox.shrink();
    return FichaPuestoView(puesto: perfil, desplazable: desplazable);
  }

  Widget _barraAcciones() {
    final cs = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(top: BorderSide(color: cs.outlineVariant)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: 12,
            runSpacing: 8,
            children: [
              TextButton(
                onPressed: _enviando ? null : () => Navigator.of(context).pop(),
                child: const Text('Cancelar'),
              ),
              FilledButton.icon(
                onPressed: (_enviando || _cargandoPerfil) ? null : _enviar,
                icon: _enviando
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_outlined),
                label: const Text('Enviar solicitud'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 15/01/2027
String _formatoFecha(DateTime f) =>
    '${f.day.toString().padLeft(2, '0')}/${f.month.toString().padLeft(2, '0')}/${f.year}';

class _AvisoError extends StatelessWidget {
  const _AvisoError({required this.mensaje});

  final String mensaje;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: cs.onErrorContainer),
          const SizedBox(width: 8),
          Expanded(child: Text(mensaje, style: TextStyle(color: cs.onErrorContainer))),
        ],
      ),
    );
  }
}
