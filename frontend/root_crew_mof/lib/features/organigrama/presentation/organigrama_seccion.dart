import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:root_crew_org_chart/features/org_chart/data/org_repository.dart';
import 'package:root_crew_org_chart/features/org_chart/presentation/org_chart_controller.dart';
import 'package:root_crew_org_chart/features/org_chart/presentation/org_chart_page.dart';

import '../../auth_tenant/domain/entities/sesion.dart';
import '../data/organigrama_desde_puestos.dart';

/// Opción "Organigrama" del menú: la pantalla de Edu con el rol y el nombre
/// del usuario que inició sesión (ya no hay selector de rol simulado).
/// Solo el Gerente de Unidad ve habilitado "Validar organigrama".
class OrganigramaSeccion extends StatefulWidget {
  const OrganigramaSeccion({super.key, required this.repositorio, required this.sesion});

  final OrgRepository repositorio;
  final Sesion sesion;

  @override
  State<OrganigramaSeccion> createState() => _OrganigramaSeccionState();
}

class _OrganigramaSeccionState extends State<OrganigramaSeccion> {
  late final OrgChartController _c = OrgChartController(widget.repositorio)
    ..rol = rolParaOrganigrama(widget.sesion.usuario.rol.name)
    ..usuario = widget.sesion.usuario.nombre
    // Con la API real el gerente solo consulta y valida (matriz RBAC).
    ..gerenteEdita = widget.repositorio is! OrgRepoRemoto
    ..cargar();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
        value: _c,
        child: const OrgChartPage(rolSimulado: false),
      );
}
