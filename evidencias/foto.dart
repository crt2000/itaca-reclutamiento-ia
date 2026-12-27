// Herramienta temporal de evidencias (no se fusiona): toma fotos reales de la
// app mientras una prueba la recorre, con las fuentes Roboto y los iconos de
// Material (las pruebas normales usan una fuente de cuadritos).
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final llaveFoto = GlobalKey();

Future<void> cargarFuentes() async {
  ByteData leer(String n) =>
      ByteData.sublistView(File('test/evidencias/fonts/$n').readAsBytesSync());
  final roboto = FontLoader('Roboto');
  for (final n in ['Roboto-Light.ttf', 'Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']) {
    roboto.addFont(Future.value(leer(n)));
  }
  await roboto.load();
  await (FontLoader('MaterialIcons')..addFont(Future.value(leer('MaterialIcons-Regular.otf'))))
      .load();
}

void pantalla(WidgetTester t, Size logico, double dpr) {
  t.view.devicePixelRatio = dpr;
  t.view.physicalSize = logico * dpr;
  addTearDown(t.view.reset);
}

Widget conFoto(Widget app) => RepaintBoundary(key: llaveFoto, child: app);

class Grabador {
  Grabador(this.carpeta);

  final String carpeta;
  final List<Map<String, Object>> cuadros = [];

  Future<void> foto(WidgetTester t, String nombre, {Offset? toque}) async {
    await t.pump();
    final ro = llaveFoto.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final dpr = t.view.devicePixelRatio;
    final archivo = '${(cuadros.length + 1).toString().padLeft(2, '0')}_$nombre.png';
    await t.runAsync(() async {
      final img = await ro.toImage(pixelRatio: dpr);
      final datos = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$carpeta/$archivo')
        ..createSync(recursive: true)
        ..writeAsBytesSync(datos!.buffer.asUint8List());
    });
    cuadros.add({
      'archivo': archivo,
      if (toque != null) 'x': toque.dx * dpr,
      if (toque != null) 'y': toque.dy * dpr,
    });
    File('$carpeta/cuadros.json').writeAsStringSync(jsonEncode(cuadros));
  }

  /// Foto con la marca del toque y luego el toque real.
  Future<void> tocar(WidgetTester t, Finder f, String nombre) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await foto(t, nombre, toque: t.getCenter(f));
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> escribir(WidgetTester t, Finder f, String texto, String nombre) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.enterText(f, texto);
    await t.pumpAndSettle();
    await foto(t, nombre);
  }

  /// Baja por la pantalla tomando una foto en cada tramo, hasta el final.
  Future<void> recorrer(WidgetTester t, String nombre, {double paso = 600, int max = 8}) async {
    final lista = find.byType(Scrollable).first;
    for (var i = 1; i <= max; i++) {
      final pos = t.state<ScrollableState>(lista).position;
      final antes = pos.pixels;
      await t.drag(lista, Offset(0, -paso));
      await t.pumpAndSettle();
      if ((pos.pixels - antes).abs() < 1) break;
      await foto(t, '${nombre}_$i');
    }
  }
}
