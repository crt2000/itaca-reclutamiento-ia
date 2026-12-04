import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_mof/features/org_chart/data/mock/org_mock_api.dart';
import 'package:root_crew_mof/features/org_chart/data/repositories/org_chart_repository_impl.dart';
import 'package:root_crew_mof/main.dart';

Future<RootCrewMofApp> _app(WidgetTester tester) async {
  final seed = await tester.runAsync(() => File(OrgMockApi.rutaSeed).readAsString());
  final repo = OrgChartRepositoryImpl(
    OrgMockApi(cargarSeed: () async => seed!, latencia: Duration.zero),
  );
  return RootCrewMofApp(repositorio: repo, modoEjemplo: true);
}

void main() {
  testWidgets('escritorio: listado y ficha del puesto al tocarlo', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(await _app(tester));
    await tester.pumpAndSettle();

    expect(find.text('Perfiles de puesto'), findsOneWidget);
    expect(find.text('Jefe de Marketing'), findsOneWidget);
    expect(find.text('10 puestos'), findsOneWidget);

    await tester.tap(find.text('Jefe de Marketing'));
    await tester.pumpAndSettle();
    expect(find.text('Funciones principales'), findsOneWidget);
    expect(find.text('Elaborar el plan anual de marketing'), findsOneWidget);
  });

  testWidgets('filtrar por unidad de negocio', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(await _app(tester));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Conversemos'));
    await tester.pumpAndSettle();
    expect(find.text('6 puestos'), findsOneWidget);
    expect(find.text('Jefe de Marketing'), findsNothing);
  });

  testWidgets('móvil: el formulario muestra los obligatorios al guardar vacío', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(await _app(tester));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nuevo puesto'));
    await tester.pumpAndSettle();
    expect(find.text('Nuevo perfil de puesto'), findsOneWidget);

    await tester.tap(find.text('Crear puesto'));
    await tester.pumpAndSettle();
    expect(find.text('El nombre del puesto es obligatorio.'), findsOneWidget);
    expect(find.text('Selecciona el área del puesto.'), findsOneWidget);

    // Deja que el aviso (SnackBar) termine antes de cerrar la prueba.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });
}
