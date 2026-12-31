import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/widgets/aviso.dart';
import '../../../core/widgets/chip_modo_ejemplo.dart';
import '../domain/indicadores.dart';
import '../domain/indicadores_repository.dart';

/// Tablero de indicadores del proceso de selección (S9-5).
/// Muestra métricas generales, gráfico por convocatoria y gráfico por fuente.
class IndicadoresPage extends StatefulWidget {
  const IndicadoresPage({
    super.key,
    required this.repositorio,
    this.modoEjemplo = false,
    this.soloUnidad = false,
  });

  final IndicadoresRepository repositorio;
  final bool modoEjemplo;

  /// true para Gerente de Unidad (ve solo las convocatorias de su unidad).
  final bool soloUnidad;

  @override
  State<IndicadoresPage> createState() => _IndicadoresPageState();
}

class _IndicadoresPageState extends State<IndicadoresPage> {
  TableroIndicadores? _tablero;
  List<IndicadorConvocatoria> _opcionesFiltro = const [];
  String? _convocatoriaId;
  bool _cargando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar({String? convocatoriaId}) async {
    setState(() {
      _cargando = true;
      _error = null;
      _convocatoriaId = convocatoriaId;
    });
    try {
      final t = await widget.repositorio.obtener(
        filtro: FiltroIndicadores(convocatoriaId: convocatoriaId),
      );
      if (!mounted) return;
      setState(() {
        _tablero = t;
        if (convocatoriaId == null) {
          _opcionesFiltro = t.convocatorias;
        }
        _cargando = false;
      });
    } on IndicadoresException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.mensaje;
        _cargando = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudieron cargar los indicadores.';
        _cargando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Indicadores'),
        actions: [
          if (widget.modoEjemplo) const ChipModoEjemplo(),
          IconButton(
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh),
            onPressed: _cargando
                ? null
                : () => _cargar(convocatoriaId: _convocatoriaId),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: _contenido(context),
        ),
      ),
    );
  }

  Widget _contenido(BuildContext context) {
    if (_cargando && _tablero == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _tablero == null) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Aviso(
              mensaje: _error!,
              icono: Icons.error_outline,
              tono: TonoAviso.error,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _cargar(convocatoriaId: _convocatoriaId),
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      );
    }

    final t = _tablero;
    if (t == null) return const SizedBox.shrink();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (widget.soloUnidad) ...[
          const Aviso(
            mensaje: 'Mostrando indicadores de las convocatorias de tu unidad.',
            icono: Icons.info_outline,
          ),
          const SizedBox(height: 12),
        ],
        if (_error != null) ...[
          Aviso(
            mensaje: _error!,
            icono: Icons.error_outline,
            tono: TonoAviso.error,
          ),
          const SizedBox(height: 12),
        ],
        _barraFiltro(context),
        const SizedBox(height: 16),
        if (_cargando)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: LinearProgressIndicator(),
          ),
        _tarjetasResumen(context, t.resumen),
        const SizedBox(height: 16),
        _tarjetaPorConvocatoria(context, t.convocatorias),
        const SizedBox(height: 16),
        _tarjetaPorFuente(context, t.fuentes),
      ],
    );
  }

  Widget _barraFiltro(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Indicadores del proceso',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Postulantes por convocatoria, desempeño por fuente y tiempo hasta la terna.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            if (_opcionesFiltro.isNotEmpty) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: _convocatoriaId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Filtrar por convocatoria',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Todas las convocatorias'),
                  ),
                  for (final c in _opcionesFiltro)
                    DropdownMenuItem<String?>(
                      value: c.convocatoriaId,
                      child: Text(
                        c.titulo,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _cargando
                    ? null
                    : (id) {
                        if (id != _convocatoriaId) _cargar(convocatoriaId: id);
                      },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tarjetasResumen(BuildContext context, ResumenIndicadores r) {
    final tiempoTexto = r.diasPublicacionATerna != null
        ? '${r.diasPublicacionATerna!.toStringAsFixed(1)} d'
        : 'Sin terna';
    final subTiempo = r.diasSolicitudATerna != null
        ? '${r.diasSolicitudATerna!.toStringAsFixed(1)} d desde solicitud'
        : 'Aún sin terna confirmada';

    final tarjetas = [
      _KpiData(
        titulo: 'Convocatorias',
        valor: '${r.convocatorias}',
        subtitulo: '${r.conTerna} con terna',
        icono: Icons.campaign_outlined,
      ),
      _KpiData(
        titulo: 'Postulantes',
        valor: '${r.postulantes}',
        subtitulo: 'Total recibidos',
        icono: Icons.people_outline,
      ),
      _KpiData(
        titulo: 'Con terna',
        valor: '${r.conTerna}',
        subtitulo: 'De ${r.convocatorias} convocatorias',
        icono: Icons.how_to_reg_outlined,
      ),
      _KpiData(
        titulo: 'Tiempo a terna',
        valor: tiempoTexto,
        subtitulo: subTiempo,
        icono: Icons.schedule_outlined,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final ancho = constraints.maxWidth;
        final columnas = ancho >= 760 ? 4 : 2;
        const espaciado = 12.0;
        final anchoTarjeta =
            (ancho - espaciado * (columnas - 1)) / columnas;

        return Wrap(
          spacing: espaciado,
          runSpacing: espaciado,
          children: [
            for (final k in tarjetas)
              SizedBox(
                width: anchoTarjeta,
                child: _KpiCard(data: k),
              ),
          ],
        );
      },
    );
  }

  Widget _tarjetaPorConvocatoria(
    BuildContext context,
    List<IndicadorConvocatoria> lista,
  ) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final maxPostulantes = lista.fold<int>(
      1,
      (m, c) => math.max(m, c.postulantes),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Postulantes por convocatoria',
              style: tema.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Comparación de postulantes recibidos, evaluados, que cumplen mínimos y en terna.',
              style: tema.textTheme.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            if (lista.isEmpty)
              const Aviso(
                mensaje: 'No hay convocatorias registradas para mostrar.',
                icono: Icons.info_outline,
              )
            else
              for (var i = 0; i < lista.length; i++) ...[
                if (i > 0) const Divider(height: 24),
                _filaConvocatoria(context, lista[i], maxPostulantes),
              ],
          ],
        ),
      ),
    );
  }

  Widget _filaConvocatoria(
    BuildContext context,
    IndicadorConvocatoria c,
    int maxPostulantes,
  ) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final proporcionPostulantes =
        maxPostulantes == 0 ? 0.0 : (c.postulantes / maxPostulantes).clamp(0.0, 1.0);
    final proporcionCumplen = c.postulantes == 0
        ? 0.0
        : (c.cumplenMinimos / maxPostulantes).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              c.titulo,
              style: tema.textTheme.titleSmall,
            ),
            Chip(
              label: Text(
                c.estado == 'cerrada' ? 'Cerrada' : 'Publicada',
              ),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        const SizedBox(height: 8),
        _BarraProporcional(
          etiqueta: 'Postulantes (${c.postulantes})',
          proporcion: proporcionPostulantes,
          color: cs.primary,
        ),
        const SizedBox(height: 6),
        _BarraProporcional(
          etiqueta: 'Cumplen mínimos (${c.cumplenMinimos})',
          proporcion: proporcionCumplen,
          color: cs.tertiary,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            _DatoChip(texto: 'Evaluados: ${c.evaluados}'),
            _DatoChip(texto: 'Pasan GDH: ${c.pasan}'),
            _DatoChip(texto: 'En terna: ${c.enTerna}'),
            if (c.diasPublicacionATerna != null)
              _DatoChip(
                texto:
                    'Terna en ${c.diasPublicacionATerna!.toStringAsFixed(1)} d (pub.) · '
                    '${(c.diasSolicitudATerna ?? 0).toStringAsFixed(1)} d (sol.)',
              ),
          ],
        ),
      ],
    );
  }

  Widget _tarjetaPorFuente(
    BuildContext context,
    List<IndicadorFuente> fuentes,
  ) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final maxPostulantes = fuentes.fold<int>(
      1,
      (m, f) => math.max(m, f.postulantes),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Candidatos por fuente',
              style: tema.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Ordenadas por porcentaje de evaluados que cumplen mínimos. '
              'Las fuentes con menos de 5 evaluados se marcan en gris.',
              style: tema.textTheme.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            if (fuentes.isEmpty)
              const Aviso(
                mensaje: 'No hay postulaciones por fuente en esta selección.',
                icono: Icons.info_outline,
              )
            else
              for (var i = 0; i < fuentes.length; i++) ...[
                if (i > 0) const Divider(height: 20),
                _filaFuente(context, fuentes[i], maxPostulantes),
              ],
          ],
        ),
      ),
    );
  }

  Widget _filaFuente(
    BuildContext context,
    IndicadorFuente f,
    int maxPostulantes,
  ) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final colorBarra = f.pocosDatos ? cs.outline : cs.secondary;
    final proporcion =
        maxPostulantes == 0 ? 0.0 : (f.postulantes / maxPostulantes).clamp(0.0, 1.0);
    final pctTexto = f.porcentajeCumplen != null
        ? '${f.porcentajeCumplen!.toStringAsFixed(1)}% cumplen'
        : 'Sin evaluados';
    final promTexto = f.puntajePromedio != null
        ? 'Prom: ${f.puntajePromedio!.toStringAsFixed(1)} pts'
        : 'Sin puntaje';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              f.etiquetaFuente,
              style: tema.textTheme.titleSmall?.copyWith(
                color: f.pocosDatos ? cs.onSurfaceVariant : cs.onSurface,
              ),
            ),
            if (f.pocosDatos)
              Chip(
                label: const Text('Pocos datos'),
                visualDensity: VisualDensity.compact,
                backgroundColor: cs.surfaceContainerHighest,
              ),
          ],
        ),
        const SizedBox(height: 6),
        _BarraProporcional(
          etiqueta: '${f.postulantes} postulantes',
          proporcion: proporcion,
          color: colorBarra,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            _DatoChip(texto: pctTexto),
            _DatoChip(texto: promTexto),
            _DatoChip(texto: 'En terna: ${f.enTerna}'),
          ],
        ),
      ],
    );
  }
}

class _KpiData {
  const _KpiData({
    required this.titulo,
    required this.valor,
    required this.subtitulo,
    required this.icono,
  });

  final String titulo;
  final String valor;
  final String subtitulo;
  final IconData icono;
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.data});

  final _KpiData data;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(data.icono, size: 18, color: cs.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    data.titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.labelLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              data.valor,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tema.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              data.subtitulo,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: tema.textTheme.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BarraProporcional extends StatelessWidget {
  const _BarraProporcional({
    required this.etiqueta,
    required this.proporcion,
    required this.color,
  });

  final String etiqueta;
  final double proporcion;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          etiqueta,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Container(
            height: 12,
            width: double.infinity,
            color: cs.surfaceContainerHighest,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: proporcion <= 0 ? 0.02 : proporcion,
              child: Container(
                decoration: BoxDecoration(
                  color: proporcion <= 0 ? cs.outlineVariant : color,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DatoChip extends StatelessWidget {
  const _DatoChip({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        texto,
        style: Theme.of(context).textTheme.labelSmall,
      ),
    );
  }
}
