import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:root_crew_org_chart/features/org_chart/data/org_repository.dart';
import 'package:root_crew_org_chart/features/org_chart/presentation/org_chart_controller.dart';
import 'package:root_crew_org_chart/features/org_chart/presentation/org_chart_page.dart';

void main() {
  testWidgets('el árbol se dibuja sin errores en una ventana de escritorio',
      (tester) async {
    tester.view.physicalSize = const Size(1272, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final c = OrgChartController(MockOrgRepository());
    await tester.runAsync(c.cargar);

    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: c,
      child: const MaterialApp(home: OrgChartPage()),
    ));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
    expect(find.text('Gerencia General'), findsWidgets);
  });
}
