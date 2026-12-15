import 'package:flutter/material.dart';

import '../../../core/widgets/aviso.dart';
import '../../../core/widgets/chip_modo_ejemplo.dart';
import '../data/seguimiento_repository.dart';
import '../domain/seguimiento.dart';

/// Pantalla pública: el postulante escribe su código y ve en qué etapa está.
/// No pide login y no muestra puntajes ni comentarios internos.
class SeguimientoPage extends StatefulWidget {
  const SeguimientoPage({
    super.key,
    required this.repositorio,
    this.modoEjemplo = false,
    this.codigosDeEjemplo = const [],
    this.codigoInicial,
  });

  final SeguimientoRepository repositorio;
  final bool modoEjemplo;

  /// Atajos para la demo (vacío en producción).
  final List<String> codigosDeEjemplo;
  final String? codigoInicial;

  @override
  State<SeguimientoPage> createState() => _SeguimientoPageState();
}

class _SeguimientoPageState extends State<SeguimientoPage> {
  final _codigo = TextEditingController();
  bool _consultando = false;
  String? _error;
  SeguimientoPostulacion? _resultado;

  @override
  void initState() {
    super.initState();
    final inicial = widget.codigoInicial;
    if (inicial != null && inicial.isNotEmpty) {
      _codigo.text = inicial;
      WidgetsBinding.instance.addPostFrameCallback((_) => _consultar());
    }
  }

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  Future<void> _consultar() async {
    final texto = _codigo.text.trim();
    if (texto.isEmpty) {
      setState(() {
        _resultado = null;
        _error = 'Escribe el código de tu postulación.';
      });
      return;
    }
    setState(() {
      _consultando = true;
      _error = null;
    });
    try {
      final r = await widget.repositorio.consultar(texto);
      if (!mounted) return;
      setState(() => _resultado = r);
    } on SeguimientoNoEncontrado {
      if (!mounted) return;
      setState(() {
        _resultado = null;
        _error = 'No encontramos ese código. Revisa que esté escrito igual que en '
            'el mensaje que recibiste al postular.';
      });
    } on SeguimientoException catch (e) {
      if (!mounted) return;
      setState(() {
        _resultado = null;
        _error = e.mensaje;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _resultado = null;
        _error = 'No pudimos consultar tu postulación. Revisa tu conexión e inténtalo de nuevo.';
      });
    } finally {
      if (mounted) setState(() => _consultando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Seguimiento de tu postulación'),
        actions: [if (widget.modoEjemplo) const ChipModoEjemplo()],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('¿Cómo va tu postulación?', style: tema.textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  Text(
                    'Escribe el código que recibiste al postular. No necesitas iniciar sesión.',
                    style: tema.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _codigo,
                    enabled: !_consultando,
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _consultar(),
                    decoration: const InputDecoration(
                      labelText: 'Código de postulación',
                      hintText: 'Ej. POST-2026-0001',
                      prefixIcon: Icon(Icons.confirmation_number_outlined),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _consultando ? null : _consultar,
                    icon: _consultando
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : const Icon(Icons.search),
                    label: const Text('Consultar'),
                  ),
                  if (widget.codigosDeEjemplo.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('Códigos de ejemplo:', style: tema.textTheme.bodySmall),
                        for (final c in widget.codigosDeEjemplo)
                          ActionChip(
                            label: Text(c),
                            onPressed: _consultando
                                ? null
                                : () {
                                    _codigo.text = c;
                                    _consultar();
                                  },
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),
                  if (_error != null)
                    Aviso(mensaje: _error!, icono: Icons.error_outline, tono: TonoAviso.error),
                  if (_resultado != null) _Resultado(seguimiento: _resultado!),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Resultado extends StatelessWidget {
  const _Resultado({required this.seguimiento});

  final SeguimientoPostulacion seguimiento;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final s = seguimiento;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.puesto, style: tema.textTheme.titleLarge),
            if (s.empresa != null) ...[
              const SizedBox(height: 2),
              Text(s.empresa!, style: tema.textTheme.bodyMedium),
            ],
            const SizedBox(height: 2),
            Text('Código ${s.codigo}', style: tema.textTheme.bodySmall),
            const SizedBox(height: 20),
            LineaDeTiempo(etapaActual: s.etapa, fechas: s.fechas),
          ],
        ),
      ),
    );
  }
}

/// Las cuatro etapas en vertical: las pasadas marcadas, la actual resaltada y
/// las que faltan en gris.
class LineaDeTiempo extends StatelessWidget {
  const LineaDeTiempo({super.key, required this.etapaActual, this.fechas = const {}});

  final EtapaPostulacion etapaActual;
  final Map<EtapaPostulacion, DateTime> fechas;

  @override
  Widget build(BuildContext context) {
    final etapas = EtapaPostulacion.values;
    return Column(
      children: [
        for (var i = 0; i < etapas.length; i++)
          _Paso(
            etapa: etapas[i],
            estado: i < etapaActual.index
                ? _EstadoPaso.hecho
                : i == etapaActual.index
                    ? (etapaActual == EtapaPostulacion.finalizada
                        ? _EstadoPaso.hecho
                        : _EstadoPaso.actual)
                    : _EstadoPaso.pendiente,
            esActual: i == etapaActual.index,
            fecha: fechas[etapas[i]],
            ultimo: i == etapas.length - 1,
          ),
      ],
    );
  }
}

String _formatoFecha(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

enum _EstadoPaso { hecho, actual, pendiente }

class _Paso extends StatelessWidget {
  const _Paso({
    required this.etapa,
    required this.estado,
    required this.esActual,
    required this.ultimo,
    this.fecha,
  });

  final EtapaPostulacion etapa;
  final _EstadoPaso estado;
  final bool esActual;
  final bool ultimo;
  final DateTime? fecha;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final pendiente = estado == _EstadoPaso.pendiente;
    final color = pendiente ? cs.outlineVariant : cs.primary;
    final icono = switch (estado) {
      _EstadoPaso.hecho => Icons.check_circle,
      _EstadoPaso.actual => Icons.radio_button_checked,
      _EstadoPaso.pendiente => Icons.radio_button_unchecked,
    };
    final estadoTexto = switch (estado) {
      _EstadoPaso.hecho => 'completada',
      _EstadoPaso.actual => 'etapa actual',
      _EstadoPaso.pendiente => 'pendiente',
    };
    return Semantics(
      label: '${etapa.etiqueta}, $estadoTexto',
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 32,
              child: Column(
                children: [
                  Icon(icono, color: color, size: 28),
                  if (!ultimo)
                    Expanded(
                      child: Container(width: 2, color: pendiente ? cs.outlineVariant : cs.primary),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: ultimo ? 0 : 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          etapa.etiqueta,
                          style: tema.textTheme.titleMedium?.copyWith(
                            fontWeight: esActual ? FontWeight.w700 : FontWeight.w500,
                            color: pendiente ? cs.onSurfaceVariant : null,
                          ),
                        ),
                        if (esActual && etapa != EtapaPostulacion.finalizada)
                          Chip(
                            label: const Text('Estás aquí'),
                            visualDensity: VisualDensity.compact,
                            backgroundColor: cs.primaryContainer,
                            side: BorderSide.none,
                            padding: EdgeInsets.zero,
                          ),
                      ],
                    ),
                    if (fecha != null)
                      Text(_formatoFecha(fecha!), style: tema.textTheme.bodySmall),
                    if (!pendiente || esActual) ...[
                      const SizedBox(height: 2),
                      Text(etapa.descripcion, style: tema.textTheme.bodyMedium),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
