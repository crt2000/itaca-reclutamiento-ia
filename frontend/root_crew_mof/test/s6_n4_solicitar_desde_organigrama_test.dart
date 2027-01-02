import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'organigrama_test.dart' show entrarAlOrganigrama, tamano;

/// S6-N4: botón "Solicitar personal" en la ficha de un puesto del organigrama.
void main() {
  Future<void> abrirFicha(WidgetTester tester, String puesto) async {
    await tester.tap(find.text(puesto).first);
    await tester.pumpAndSettle();
  }

  testWidgets('el gerente solicita personal desde el puesto y llega con el puesto ya elegido',
      (tester) async {
    tamano(tester, const Size(1400, 900));
    await entrarAlOrganigrama(tester, 'gerente@grupoitaca.test');

    await abrirFicha(tester, 'Community Manager');
    expect(find.widgetWithText(FilledButton, 'Solicitar personal'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Solicitar personal'));
    await tester.pumpAndSettle();

    // Pantalla de Dayana con el puesto ya elegido: se ve su perfil (MOF).
    expect(find.text('Puesto que necesitas cubrir *'), findsOneWidget);
    expect(find.text('Elige un puesto para ver su perfil (MOF).'), findsNothing);
    expect(find.text('Enviar solicitud'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('en un área no aparece el botón', (tester) async {
    tamano(tester, const Size(1400, 900));
    await entrarAlOrganigrama(tester, 'gerente@grupoitaca.test');
    await abrirFicha(tester, 'Marketing');
    expect(find.widgetWithText(FilledButton, 'Solicitar personal'), findsNothing);
  });

  testWidgets('la analista de GDH no ve el botón en un puesto', (tester) async {
    tamano(tester, const Size(1400, 900));
    await entrarAlOrganigrama(tester, 'analista@grupoitaca.test');
    await abrirFicha(tester, 'Community Manager');
    expect(find.text('Ficha MOF (provisional)'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Solicitar personal'), findsNothing);
  });
}
