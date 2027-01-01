import 'package:flutter/material.dart';

import '../../../core/files/servicio_archivos.dart';
import '../../../core/widgets/chip_modo_ejemplo.dart';
import '../domain/oferta_publica.dart';
import '../domain/postulacion_repository.dart';
import 'oferta_page.dart';
import 'widgets_portal.dart';

/// S7-3 · Portal público: convocatorias publicadas. No pide iniciar sesión.
class OfertasPage extends StatefulWidget {
  const OfertasPage({
    super.key,
    required this.repositorio,
    required this.archivos,
    this.alSeguirPostulacion,
    this.fuente,
    this.modoEjemplo = false,
  });

  final PostulacionRepository repositorio;
  final ServicioArchivos archivos;

  /// Abre el seguimiento de Edu (S7-4), opcionalmente con un código.
  final void Function(String? codigo)? alSeguirPostulacion;
  final String? fuente;
  final bool modoEjemplo;

  @override
  State<OfertasPage> createState() => _OfertasPageState();
}

class _OfertasPageState extends State<OfertasPage> {
  late Future<List<OfertaPublica>> _ofertas = widget.repositorio.ofertas();

  void _recargar() => setState(() => _ofertas = widget.repositorio.ofertas());

  void _abrir(OfertaPublica o) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => OfertaPage(
        repositorio: widget.repositorio,
        archivos: widget.archivos,
        ofertaId: o.id,
        oferta: o,
        fuente: widget.fuente,
        alSeguirPostulacion: widget.alSeguirPostulacion,
        modoEjemplo: widget.modoEjemplo,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Trabaja con nosotros'),
        actions: [if (widget.modoEjemplo) const ChipModoEjemplo()],
      ),
      body: FutureBuilder<List<OfertaPublica>>(
        future: _ofertas,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.hasError) {
            return _Mensaje(
              icono: Icons.wifi_off_outlined,
              texto: '${s.error}',
              accion: FilledButton.tonal(onPressed: _recargar, child: const Text('Reintentar')),
            );
          }
          final ofertas = s.data ?? const [];
          return RefreshIndicator(
            onRefresh: () async => _recargar(),
            child: MarcoPortal(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  Text('Convocatorias abiertas', style: tema.textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text(
                    'Elige una, revisa los requisitos y postula desde tu celular en pocos minutos.',
                    style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 16),
                  if (ofertas.isEmpty)
                    const _Mensaje(
                      icono: Icons.work_off_outlined,
                      texto: 'Por ahora no hay convocatorias abiertas. Vuelve pronto.',
                    ),
                  for (final o in ofertas) ...[
                    _TarjetaOferta(oferta: o, onTap: () => _abrir(o)),
                    const SizedBox(height: 12),
                  ],
                  if (widget.alSeguirPostulacion != null) ...[
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton.icon(
                        onPressed: () => widget.alSeguirPostulacion!(null),
                        icon: const Icon(Icons.manage_search),
                        label: const Text('¿Ya postulaste? Sigue tu postulación'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TarjetaOferta extends StatelessWidget {
  const _TarjetaOferta({required this.oferta, required this.onTap});

  final OfertaPublica oferta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: tema.colorScheme.outlineVariant),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(oferta.puesto, style: tema.textTheme.titleMedium)),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: 2),
              Text(oferta.empresa, style: tema.textTheme.bodySmall),
              const SizedBox(height: 10),
              DatosOferta(oferta: oferta),
            ],
          ),
        ),
      ),
    );
  }
}

class _Mensaje extends StatelessWidget {
  const _Mensaje({required this.icono, required this.texto, this.accion});

  final IconData icono;
  final String texto;
  final Widget? accion;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icono, size: 48, color: Theme.of(context).colorScheme.outline),
              const SizedBox(height: 12),
              Text(texto, textAlign: TextAlign.center),
              if (accion != null) ...[const SizedBox(height: 16), accion!],
            ],
          ),
        ),
      );
}
