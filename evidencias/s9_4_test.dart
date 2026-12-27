// Evidencia S9-4 (temporal): capturas del informe en escritorio y celular, y el PDF.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_mof/app/hub_app.dart';
import 'package:root_crew_mof/features/candidatos/data/candidatos_en_memoria.dart';
import 'package:root_crew_mof/features/informes/data/informes_en_memoria.dart';

import '../helpers/mock_helpers.dart';
import 'foto.dart';

Future<void> volver(WidgetTester t) async {
  await t.pageBack();
  await t.pumpAndSettle();
}

void main() {
  setUpAll(cargarFuentes);

  test('PDF de dos candidatos de prueba', () async {
    final repo = InformesEnMemoria(CandidatosEnMemoria(latencia: Duration.zero));
    for (final (id, nombre) in [('cand-001', 'Ana_92'), ('cand-004', 'Jorge_40')]) {
      final bytes = await repo.descargarPdf(id);
      File('build/evidencias/pdf/Informe_$nombre.pdf')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes);
    }
  });

  testWidgets('capturas S9-4', (t) async {
    pantalla(t, const Size(1440, 900), 1.5);
    await t.pumpWidget(conFoto(HubItacaApp(entorno: entornoDePrueba())));
    await t.pumpAndSettle();
    final e = Grabador('build/evidencias/escritorio');

    await t.enterText(find.widgetWithText(TextFormField, 'Correo'), 'analista@grupoitaca.test');
    await t.enterText(find.widgetWithText(TextFormField, 'Contraseña'), passwordDemo);
    await t.tap(find.text('Ingresar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Convocatorias').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Analista de Contenidos'));
    await t.pumpAndSettle();
    await t.tap(find.text('Ver postulantes'));
    await t.pumpAndSettle();

    Future<void> informe(Grabador g, String nombre, String archivo, {bool descargar = false}) async {
      await t.ensureVisible(find.text(nombre));
      await t.pumpAndSettle();
      await t.tap(find.text(nombre));
      await t.pumpAndSettle();
      await g.tocar(t, find.text('Ver informe'), '${archivo}_detalle_ver_informe');
      await g.foto(t, archivo);
      await g.recorrer(t, archivo, paso: 650, max: 10);
      if (descargar) {
        await g.tocar(t, find.text('Descargar PDF'), '${archivo}_descargar');
        await g.foto(t, '${archivo}_descargado');
        await t.pump(const Duration(seconds: 5));
        await t.pumpAndSettle();
      }
      await volver(t);
      await volver(t);
    }

    await informe(e, 'Ana María Quispe Torres', 'ana_92', descargar: true);
    await informe(e, 'Luis Fernando Ramos Chunga', 'luis_71');
    await informe(e, 'Jorge Paredes Núñez', 'jorge_40');

    pantalla(t, const Size(390, 844), 3);
    await t.pumpAndSettle();
    final c = Grabador('build/evidencias/celular');
    await informe(c, 'Ana María Quispe Torres', 'ana_92', descargar: true);
    await informe(c, 'Jorge Paredes Núñez', 'jorge_40');
  });
}
