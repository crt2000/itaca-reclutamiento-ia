import 'package:flutter/material.dart';

import 'app/entorno.dart';
import 'app/hub_app.dart';
import 'core/theme/app_theme.dart';
import 'features/org_chart/domain/repositories/org_chart_repository.dart';
import 'features/org_chart/presentation/pages/puestos_page.dart';

/// Arranca la app completa (login + menú por rol). Ver lib/app/entorno.dart
/// para las opciones de `--dart-define` (USE_MOCK, API_BASE_URL, ...).
void main() {
  runApp(HubItacaApp(entorno: Entorno.desdeEntorno()));
}

/// Solo el módulo de perfiles de puesto, sin login (versión de la Semana 4).
/// Lo usan las pruebas de Dayana (test/widget_test.dart).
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
