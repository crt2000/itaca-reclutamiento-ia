import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/utils/formato.dart';
import '../../../core/widgets/chip_modo_ejemplo.dart';
import '../../org_chart/presentation/widgets/comunes.dart';
import '../domain/convocatoria.dart';
import '../domain/convocatorias_repository.dart';
import 'convocatoria_detalle_page.dart';
import 'estado_convocatoria_chip.dart';

/// Bandeja de convocatorias (S7-5).
///  - GDH: ve las de su empresa, edita los textos, las envía a revisión, las devuelve y las publica.
///  - Gerente: solo consulta las de su unidad.
class ConvocatoriasPage extends StatefulWidget {
  const ConvocatoriasPage({
    super.key,
    required this.repositorio,
    required this.puedeGestionar,
    this.modoEjemplo = false,
    this.alVerPostulantes,
  });

  final ConvocatoriasRepository repositorio;

  /// S8-4 (Dayana): abre los postulantes de una convocatoria publicada. null = sin botón.
  final void Function(BuildContext context, Convocatoria convocatoria)? alVerPostulantes;

  /// true para GDH (puede editar y publicar). false: solo lectura.
  final bool puedeGestionar;
  final bool modoEjemplo;

  @override
  State<ConvocatoriasPage> createState() => _ConvocatoriasPageState();
}

class _ConvocatoriasPageState extends State<ConvocatoriasPage> {
  EstadoConvocatoria? _estado;
  List<Convocatoria> _items = const [];
  bool _cargando = true;
  String? _error;
  int _peticion = 0;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final n = ++_peticion;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final r = await widget.repositorio.listar(estado: _estado);
      if (!mounted || n != _peticion) return;
      setState(() {
        _items = r;
        _cargando = false;
      });
    } on Object catch (e) {
      if (!mounted || n != _peticion) return;
      setState(() {
        _error = e is ApiException && e.codigo == 404
            ? 'El servidor todavía no tiene el módulo de convocatorias.'
            : mensajeParaUsuario(e);
        _cargando = false;
      });
    }
  }

  static String _etiquetaFiltro(EstadoConvocatoria? e) => switch (e) {
        null => 'Todas',
        EstadoConvocatoria.borrador => 'Borradores',
        EstadoConvocatoria.enRevision => 'En revisión',
        EstadoConvocatoria.publicada => 'Publicadas',
      };

  void _filtrar(EstadoConvocatoria? estado) {
    if (estado == _estado) return;
    setState(() => _estado = estado);
    _cargar();
  }

  /// Actualiza una convocatoria cambiada en el detalle; si ya no cumple el filtro, la quita.
  void _reemplazar(Convocatoria c) {
    setState(() {
      final i = _items.indexWhere((x) => x.id == c.id);
      if (i < 0) return;
      _items = [..._items];
      if (_estado != null && c.estado != _estado) {
        _items.removeAt(i);
      } else {
        _items[i] = c;
      }
    });
  }

  void _abrir(Convocatoria c) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConvocatoriaDetallePage(
          repositorio: widget.repositorio,
          convocatoria: c,
          puedeGestionar: widget.puedeGestionar,
          alCambiar: _reemplazar,
          modoEjemplo: widget.modoEjemplo,
          alVerPostulantes: widget.alVerPostulantes,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Convocatorias'),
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
            child: SizedBox(
              width: double.infinity,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final e in <EstadoConvocatoria?>[null, ...EstadoConvocatoria.values])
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
    if (_cargando && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return ErrorVista(mensaje: _error!, onReintentar: _cargar);
    }
    if (_items.isEmpty) {
      return const VistaVacia(
        icono: Icons.campaign_outlined,
        mensaje: 'No hay convocatorias con este filtro.\n'
            'Se generan al aprobar una solicitud de personal.',
      );
    }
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
                  plural(_items.length, 'convocatoria'),
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            );
          }
          final c = _items[i - 1];
          return _Centrado(child: _TarjetaConvocatoria(convocatoria: c, onTap: () => _abrir(c)));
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
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 880), child: child),
      );
}

class _TarjetaConvocatoria extends StatelessWidget {
  const _TarjetaConvocatoria({required this.convocatoria, required this.onTap});

  final Convocatoria convocatoria;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final c = convocatoria;
    final secundario = tema.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cs.outlineVariant),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Text(c.puestoNombre, style: tema.textTheme.titleMedium)),
                  const SizedBox(width: 12),
                  EstadoConvocatoriaChip(estado: c.estado),
                ],
              ),
              const SizedBox(height: 4),
              Text(c.titulo, style: tema.textTheme.bodyMedium),
              const SizedBox(height: 8),
              Text(
                [
                  plural(c.cantidad, 'vacante'),
                  if (c.fechaRequerida != null) 'para el ${formatearFecha(c.fechaRequerida)}',
                  if (c.editado) 'editada por GDH',
                ].join(' · '),
                style: secundario,
              ),
              if (c.perfilDesactualizado && !c.publicada) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, size: 18, color: cs.error),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'El perfil del puesto cambió: revísalo antes de publicar.',
                        style: tema.textTheme.bodySmall?.copyWith(color: cs.error),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
