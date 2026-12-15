import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_mof/features/seguimiento/data/seguimiento_repository.dart';
import 'package:root_crew_mof/features/seguimiento/domain/seguimiento.dart';
import 'package:root_crew_mof/features/seguimiento/presentation/seguimiento_page.dart';

Future<void> abrir(WidgetTester t, SeguimientoRepository repo, {Size tamano = const Size(1000, 900)}) async {
  t.view.physicalSize = tamano;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  await t.pumpWidget(MaterialApp(
    home: SeguimientoPage(
      repositorio: repo,
      codigosDeEjemplo: SeguimientoEnMemoria.codigosDeEjemplo,
    ),
  ));
}

Future<void> consultar(WidgetTester t, String codigo) async {
  await t.enterText(find.byType(TextField), codigo);
  await t.tap(find.text('Consultar'));
  await t.pumpAndSettle();
}

void main() {
  final repo = SeguimientoEnMemoria(demora: Duration.zero);

  testWidgets('código válido: muestra el puesto y las 4 etapas', (t) async {
    await abrir(t, repo);
    await consultar(t, 'POST-2026-0002');
    expect(find.text('Agente de Atención'), findsOneWidget);
    for (final e in EtapaPostulacion.values) {
      expect(find.text(e.etiqueta), findsOneWidget);
    }
    expect(find.text('Estás aquí'), findsOneWidget);
  });

  testWidgets('acepta minúsculas y espacios', (t) async {
    await abrir(t, repo);
    await consultar(t, '  post-2026-0001 ');
    expect(find.text('Community Manager'), findsOneWidget);
  });

  test('cada código de ejemplo marca su propia etapa', () async {
    final esperadas = {
      'POST-2026-0001': EtapaPostulacion.recibida,
      'POST-2026-0002': EtapaPostulacion.enRevision,
      'POST-2026-0003': EtapaPostulacion.entrevista,
      'POST-2026-0004': EtapaPostulacion.finalizada,
    };
    for (final c in esperadas.entries) {
      expect((await repo.consultar(c.key)).etapa, c.value);
    }
  });

  testWidgets('finalizada: todo completado y sin "Estás aquí"', (t) async {
    await abrir(t, repo);
    await consultar(t, 'POST-2026-0004');
    expect(find.text('Estás aquí'), findsNothing);
    expect(find.byIcon(Icons.check_circle), findsNWidgets(4));
  });

  testWidgets('código inexistente: aviso claro y sin resultado', (t) async {
    await abrir(t, repo);
    await consultar(t, 'XXX');
    expect(find.textContaining('No encontramos ese código'), findsOneWidget);
    expect(find.text('Estás aquí'), findsNothing);
  });

  testWidgets('vacío: pide escribir el código', (t) async {
    await abrir(t, repo);
    await t.tap(find.text('Consultar'));
    await t.pump();
    expect(find.text('Escribe el código de tu postulación.'), findsOneWidget);
  });

  testWidgets('no muestra puntajes ni comentarios internos', (t) async {
    await abrir(t, repo);
    await consultar(t, 'POST-2026-0003');
    for (final prohibido in ['puntaje', 'Puntaje', 'ranking', 'comentario', 'Comentario', 'nota interna']) {
      expect(find.textContaining(prohibido), findsNothing, reason: prohibido);
    }
  });

  testWidgets('chip de ejemplo consulta directo', (t) async {
    await abrir(t, repo);
    await t.tap(find.widgetWithText(ActionChip, 'POST-2026-0003'));
    await t.pumpAndSettle();
    expect(find.text('Diseñador Gráfico'), findsOneWidget);
  });

  testWidgets('celular: se ve completo sin desbordar', (t) async {
    await abrir(t, repo, tamano: const Size(390, 800));
    await consultar(t, 'POST-2026-0004');
    expect(find.text('Analista de Calidad'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('falla de red: muestra el mensaje y se puede reintentar', (t) async {
    await abrir(t, _Falla());
    await consultar(t, 'POST-2026-0001');
    expect(find.text('Sin conexión'), findsOneWidget);
    expect(find.text('Consultar'), findsOneWidget);
  });
}

class _Falla implements SeguimientoRepository {
  @override
  Future<SeguimientoPostulacion> consultar(String codigo) =>
      throw const SeguimientoException('Sin conexión');
}
