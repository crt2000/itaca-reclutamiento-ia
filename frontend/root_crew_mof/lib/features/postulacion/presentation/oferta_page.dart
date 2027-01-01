import 'package:flutter/material.dart';

import '../../../core/files/servicio_archivos.dart';
import '../../../core/widgets/chip_modo_ejemplo.dart';
import '../domain/oferta_publica.dart';
import '../domain/postulacion_repository.dart';
import 'postular_page.dart';
import 'widgets_portal.dart';

/// S7-3 · Detalle público de una convocatoria y botón "Postular".
/// Se abre desde la lista o con el enlace directo `?convocatoria=ID&f=fuente` (S7-1).
class OfertaPage extends StatefulWidget {
  const OfertaPage({
    super.key,
    required this.repositorio,
    required this.archivos,
    required this.ofertaId,
    this.oferta,
    this.fuente,
    this.alSeguirPostulacion,
    this.modoEjemplo = false,
  });

  final PostulacionRepository repositorio;
  final ServicioArchivos archivos;
  final String ofertaId;

  /// Si ya se tiene (desde la lista), no se vuelve a pedir.
  final OfertaPublica? oferta;
  final String? fuente;
  final void Function(String? codigo)? alSeguirPostulacion;
  final bool modoEjemplo;

  @override
  State<OfertaPage> createState() => _OfertaPageState();
}

class _OfertaPageState extends State<OfertaPage> {
  late Future<OfertaPublica> _oferta = _cargar();

  Future<OfertaPublica> _cargar() async =>
      widget.oferta ?? await widget.repositorio.oferta(widget.ofertaId);

  void _postular(OfertaPublica o) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PostularPage(
        oferta: o,
        repositorio: widget.repositorio,
        archivos: widget.archivos,
        fuente: widget.fuente,
        alSeguirPostulacion: widget.alSeguirPostulacion,
        modoEjemplo: widget.modoEjemplo,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<OfertaPublica>(
      future: _oferta,
      builder: (context, s) {
        final o = s.data;
        return Scaffold(
          appBar: AppBar(
            title: Text(o?.puesto ?? 'Convocatoria'),
            actions: [if (widget.modoEjemplo) const ChipModoEjemplo()],
          ),
          body: switch (s.connectionState) {
            ConnectionState.done when s.hasError => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.search_off, size: 48),
                      const SizedBox(height: 12),
                      Text('${s.error}', textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      FilledButton.tonal(
                        onPressed: () => setState(() => _oferta = _cargar()),
                        child: const Text('Reintentar'),
                      ),
                    ],
                  ),
                ),
              ),
            ConnectionState.done => _Detalle(oferta: o!),
            _ => const Center(child: CircularProgressIndicator()),
          },
          bottomNavigationBar: o == null
              ? null
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: MarcoPortal(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        onPressed: () => _postular(o),
                        icon: const Icon(Icons.send_outlined),
                        label: const Text('Postular'),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class _Detalle extends StatelessWidget {
  const _Detalle({required this.oferta});

  final OfertaPublica oferta;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final o = oferta;
    return MarcoPortal(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text(o.titulo, style: tema.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(o.empresa, style: tema.textTheme.bodyMedium),
          const SizedBox(height: 12),
          DatosOferta(oferta: o),
          const SizedBox(height: 20),
          // Texto plano tal como lo publicó GDH (no es HTML).
          SelectableText(o.descripcion, style: tema.textTheme.bodyLarge?.copyWith(height: 1.45)),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: tema.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.timer_outlined, color: tema.colorScheme.onSecondaryContainer),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Postular toma unos 5 minutos: tus datos, tu CV (PDF o Word, máx. 5 MB)'
                    '${o.preguntas.isEmpty ? '' : ', ${o.preguntas.length} pregunta${o.preguntas.length == 1 ? '' : 's'} sobre el puesto'}'
                    ' y tu autorización para usar tus datos.',
                    style: TextStyle(color: tema.colorScheme.onSecondaryContainer),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
