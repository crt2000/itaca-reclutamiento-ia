import 'package:flutter/material.dart';

import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'features/org_chart/domain/repositories/org_chart_repository.dart';
import 'features/org_chart/org_chart_module.dart';
import 'features/org_chart/presentation/pages/puestos_page.dart';

void main() {
  final config = AppConfig.desdeEntorno();
  runApp(
    RootCrewMofApp(
      repositorio: OrgChartModule.crearRepositorio(config),
      modoEjemplo: config.usarMock,
    ),
  );
}

class RootCrewMofApp extends StatelessWidget {
  const RootCrewMofApp({
    super.key,
    required this.repositorio,
    this.modoEjemplo = false,
  });

  final OrgChartRepository repositorio;
  final bool modoEjemplo;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Perfiles de puesto · Root Crew Code',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.claro(),
      darkTheme: AppTheme.oscuro(),
      themeMode: ThemeMode.light,
      home: PuestosPage(repositorio: repositorio, modoEjemplo: modoEjemplo),
    );
  }
}
