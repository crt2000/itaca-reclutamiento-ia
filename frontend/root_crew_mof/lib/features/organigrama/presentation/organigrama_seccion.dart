import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:root_crew_org_chart/features/org_chart/data/org_repository.dart';
import 'package:root_crew_org_chart/features/org_chart/domain/org_models.dart';
import 'package:root_crew_org_chart/features/org_chart/presentation/org_chart_controller.dart';
import 'package:root_crew_org_chart/features/org_chart/presentation/org_chart_page.dart';

import '../../auth_tenant/domain/entities/sesion.dart';
import '../../org_chart/domain/repositories/org_chart_repository.dart';
import '../../recruitment/domain/solicitud_personal.dart';
import '../../recruitment/domain/solicitudes_repository.dart';
import '../../recruitment/presentation/solicitar_personal_page.dart';
import '../data/organigrama_desde_puestos.dart';

/// Opción "Organigrama" del menú: la pantalla de Edu con el rol y el nombre
/// del usuario que inició sesión (ya no hay selector de rol simulado).
/// Solo el Gerente de Unidad ve habilitado "Validar organigrama".
///
/// S6-N4: si recibe [solicitudes] (solo el gerente), la ficha de cada puesto
/// muestra "Solicitar personal", que abre la pantalla de Dayana con ese puesto
/// ya elegido.
class OrganigramaSeccion extends StatefulWidget {
  const OrganigramaSeccion({
    super.key,
    required this.repositorio,
    required this.sesion,
    this.puestos,
    this.solicitudes,
    this.solicitudesDeEjemplo = false,
  });

  final OrgRepository repositorio;
  final Sesion sesion;

  /// Puestos de la empresa (para la pantalla "Solicitar personal").
  final OrgChartRepository? puestos;

  /// null: no se muestra "Solicitar personal".
  final SolicitudesRepository? solicitudes;
  final bool solicitudesDeEjemplo;

  @override
  State<OrganigramaSeccion> createState() => _OrganigramaSeccionState();
}

class _OrganigramaSeccionState extends State<OrganigramaSeccion> {
  late final OrgChartController _c = OrgChartController(widget.repositorio)
    ..rol = rolParaOrganigrama(widget.sesion.usuario.rol.name)
    ..usuario = widget.sesion.usuario.nombre
    // Con la API real el gerente solo consulta y valida (matriz RBAC).
    ..gerenteEdita = widget.repositorio is! OrgRepoRemoto
    ..accionPuesto = _botonSolicitar
    ..cargar();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// "p12" → 12. Los nodos aún sin guardar (ids temporales) no tienen puesto real.
  static int? _idPuesto(String nodoId) =>
      nodoId.startsWith('p') ? int.tryParse(nodoId.substring(1)) : null;

  Widget? _botonSolicitar(BuildContext context, OrgNodo puesto) {
    final puestos = widget.puestos;
    final solicitudes = widget.solicitudes;
    final id = _idPuesto(puesto.id);
    if (puestos == null || solicitudes == null || id == null) return null;
    return Align(
      alignment: Alignment.centerLeft,
      child: FilledButton.icon(
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Solicitar personal'),
        onPressed: () async {
          // Se toman antes de cerrar la ficha: después ese contexto ya no existe.
          final navegador = Navigator.of(context);
          final mensajes = ScaffoldMessenger.of(context);
          navegador.pop();
          final creada = await navegador.push<SolicitudPersonal>(
            MaterialPageRoute(
              builder: (_) => SolicitarPersonalPage(
                puestos: puestos,
                solicitudes: solicitudes,
                puestoInicialId: id,
                modoEjemplo: widget.solicitudesDeEjemplo,
              ),
            ),
          );
          if (creada != null) {
            mensajes.showSnackBar(
              SnackBar(content: Text('Solicitud enviada a GDH: ${creada.puestoNombre}.')),
            );
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
        value: _c,
        child: const OrgChartPage(rolSimulado: false),
      );
}
