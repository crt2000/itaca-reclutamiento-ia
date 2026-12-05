import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'features/org_chart/data/org_repository.dart';
import 'features/org_chart/presentation/org_chart_controller.dart';
import 'features/org_chart/presentation/org_chart_page.dart';

void main() {
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      // Para conectar la API real: reemplazar MockOrgRepository por ApiOrgRepository.
      create: (_) {
        final c = OrgChartController(MockOrgRepository());
        c.cargar().then((_) async {
          // flutter run --dart-define=DEMO=true  -> se reproduce sola.
          if (const bool.fromEnvironment('DEMO')) {
            await Future<void>.delayed(const Duration(seconds: 12));
            await c.reproducirDemo();
          }
        });
        return c;
      },
      child: MaterialApp(
        title: 'Organigrama · Root Crew Code',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
          useMaterial3: true,
        ),
        home: const OrgChartPage(),
      ),
    );
  }
}
