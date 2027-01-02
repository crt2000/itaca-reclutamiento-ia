import 'package:flutter/material.dart';

import '../../../core/files/servicio_archivos.dart';
import '../../../core/utils/formato.dart';
import '../../../core/widgets/chip_modo_ejemplo.dart';
import '../../org_chart/presentation/widgets/comunes.dart';
import '../../informes/domain/informes_repository.dart';
import '../domain/candidato.dart';
import '../domain/candidatos_repository.dart';
import 'candidato_detalle_page.dart';
import 'widgets_candidato.dart';

/// Lista simple de candidatos de una convocatoria, de mayor a menor puntaje,
/// para llegar al detalle (S8-4).
///
/// La bandeja completa de GDH (filtros, orden y "pasa / no pasa" con comentario)
/// es la tarea S8-3 de Isabel: puede reemplazar esta pantalla y abrir
/// [CandidatoDetallePage] desde la suya.
class CandidatosConvocatoriaPage extends StatefulWidget {
  const CandidatosConvocatoriaPage({
    super.key,
    required this.repositorio,
    required this.convocatoriaId,
    required this.puesto,
    required this.archivos,
    this.modoEjemplo = false,
    this.informes,
  });

  final CandidatosRepository repositorio;
  final String convocatoriaId;
  final String puesto;
  final ServicioArchivos archivos;
  final bool modoEjemplo;

  /// S9-4: informe por candidato (botón en el detalle).
  final InformesRepository? informes;

  @override
  State<CandidatosConvocatoriaPage> createState() => _CandidatosConvocatoriaPageState();
}

class _CandidatosConvocatoriaPageState extends State<CandidatosConvocatoriaPage> {
  late Future<List<CandidatoResumen>> _lista = widget.repositorio.listar(widget.convocatoriaId);

  void _abrir(CandidatoResumen c) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => CandidatoDetallePage(
        repositorio: widget.repositorio,
        candidatoId: c.id,
        archivos: widget.archivos,
        modoEjemplo: widget.modoEjemplo,
        informes: widget.informes,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('Postulantes · ${widget.puesto}'),
        actions: [if (widget.modoEjemplo) const ChipModoEjemplo()],
      ),
      body: FutureBuilder<List<CandidatoResumen>>(
        future: _lista,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.hasError) {
            return ErrorVista(
              mensaje: '${s.error}',
              onReintentar: () => setState(
                  () => _lista = widget.repositorio.listar(widget.convocatoriaId)),
            );
          }
          final items = s.data ?? const [];
          if (items.isEmpty) {
            return const VistaVacia(
              icono: Icons.person_search_outlined,
              mensaje: 'Todavía no hay postulantes en esta convocatoria.',
            );
          }
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: items.length,
                separatorBuilder: (_, __) => const Divider(height: 1, indent: 76),
                itemBuilder: (context, i) {
                  final c = items[i];
                  // En celular la etiqueta va debajo para no apretar el nombre.
                  final angosto = MediaQuery.sizeOf(context).width < 600;
                  final decision = DecisionChip(decision: c.decision);
                  return ListTile(
                    onTap: () => _abrir(c),
                    leading: PuntajeCirculo(puntaje: c.puntaje, tamano: 44),
                    title: Text(c.nombreCompleto),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          [
                            c.codigo,
                            if (c.cumpleMinimos == false) 'No cumple un mínimo',
                            if (c.postuladoEn != null) formatearFecha(c.postuladoEn),
                          ].join(' · '),
                          style: c.cumpleMinimos == false
                              ? TextStyle(color: tema.colorScheme.error)
                              : null,
                        ),
                        if (angosto) ...[const SizedBox(height: 6), decision],
                      ],
                    ),
                    trailing: angosto ? null : decision,
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}
