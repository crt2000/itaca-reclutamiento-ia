import 'package:flutter/material.dart';

import '../../../core/widgets/chip_modo_ejemplo.dart';
import '../../org_chart/domain/repositories/org_chart_repository.dart';
import '../../org_chart/presentation/widgets/comunes.dart';
import '../domain/solicitud_personal.dart';
import '../domain/solicitudes_repository.dart';
import 'solicitar_personal_page.dart';

/// Sección "Solicitudes" del Gerente de Unidad: sus solicitudes con su estado
/// y el botón "Solicitar personal".
class MisSolicitudesPage extends StatefulWidget {
  const MisSolicitudesPage({
    super.key,
    required this.solicitudes,
    required this.puestos,
    this.modoEjemplo = false,
  });

  final SolicitudesRepository solicitudes;
  final OrgChartRepository puestos;
  final bool modoEjemplo;

  @override
  State<MisSolicitudesPage> createState() => _MisSolicitudesPageState();
}

class _MisSolicitudesPageState extends State<MisSolicitudesPage> {
  bool _cargando = true;
  String? _error;
  List<SolicitudPersonal> _items = const [];

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final items = await widget.solicitudes.listarMias();
      if (!mounted) return;
      setState(() {
        _items = items;
        _cargando = false;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _cargando = false;
      });
    }
  }

  Future<void> _solicitar() async {
    final creada = await Navigator.of(context).push<SolicitudPersonal>(
      MaterialPageRoute(
        builder: (_) => SolicitarPersonalPage(
          puestos: widget.puestos,
          solicitudes: widget.solicitudes,
          modoEjemplo: widget.modoEjemplo,
        ),
      ),
    );
    if (!mounted || creada == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Solicitud de "${creada.puestoNombre}" enviada a GDH.')),
    );
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final Widget cuerpo;
    if (_cargando) {
      cuerpo = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      cuerpo = ErrorVista(mensaje: _error!, onReintentar: _cargar);
    } else if (_items.isEmpty) {
      cuerpo = const VistaVacia(
        icono: Icons.person_add_alt,
        mensaje: 'Aún no has solicitado personal.\nUsa "Solicitar personal" para empezar.',
      );
    } else {
      cuerpo = Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: RefreshIndicator(
            onRefresh: _cargar,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
              itemCount: _items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) => _TarjetaSolicitud(solicitud: _items[i]),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Solicitudes de personal'),
        actions: [
          if (widget.modoEjemplo) const ChipModoEjemplo(),
          IconButton(tooltip: 'Recargar', icon: const Icon(Icons.refresh), onPressed: _cargar),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _solicitar,
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Solicitar personal'),
      ),
      body: cuerpo,
    );
  }
}

class _TarjetaSolicitud extends StatelessWidget {
  const _TarjetaSolicitud({required this.solicitud});

  final SolicitudPersonal solicitud;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final s = solicitud;
    final f = s.fechaRequerida;
    final fecha = '${f.day.toString().padLeft(2, '0')}/${f.month.toString().padLeft(2, '0')}/${f.year}';
    final datos = [
      if (s.areaNombre != null) s.areaNombre!,
      '${s.cantidad} ${s.cantidad == 1 ? 'persona' : 'personas'}',
      'para el $fecha',
    ].join(' · ');

    return SeccionCard(
      titulo: s.puestoNombre,
      icono: Icons.badge_outlined,
      subtitulo: datos,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(alignment: Alignment.centerLeft, child: EstadoSolicitudChip(estado: s.estado)),
          const SizedBox(height: 8),
          Text(s.motivo, maxLines: 3, overflow: TextOverflow.ellipsis),
          if (s.estado == EstadoSolicitud.observada && s.comentarioGdh != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: cs.tertiaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.comment_outlined, size: 18, color: cs.onTertiaryContainer),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'GDH: ${s.comentarioGdh}',
                      style: TextStyle(color: cs.onTertiaryContainer),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class EstadoSolicitudChip extends StatelessWidget {
  const EstadoSolicitudChip({super.key, required this.estado});

  final EstadoSolicitud estado;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (fondo, texto, icono) = switch (estado) {
      EstadoSolicitud.borrador => (cs.surfaceContainerHighest, cs.onSurfaceVariant, Icons.edit_outlined),
      EstadoSolicitud.enviada => (cs.secondaryContainer, cs.onSecondaryContainer, Icons.schedule),
      EstadoSolicitud.aprobada => (cs.primaryContainer, cs.onPrimaryContainer, Icons.check_circle_outline),
      EstadoSolicitud.observada => (cs.errorContainer, cs.onErrorContainer, Icons.report_outlined),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 16, color: texto),
          const SizedBox(width: 6),
          Text(estado.etiqueta, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: texto)),
        ],
      ),
    );
  }
}
