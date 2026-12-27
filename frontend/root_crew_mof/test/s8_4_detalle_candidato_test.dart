import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_mof/app/hub_app.dart';
import 'package:root_crew_mof/features/candidatos/data/candidatos_en_memoria.dart';
import 'package:root_crew_mof/features/candidatos/data/candidatos_json.dart';
import 'package:root_crew_mof/features/candidatos/domain/candidato.dart';
import 'package:root_crew_mof/features/candidatos/presentation/candidato_detalle_page.dart';

import 'helpers/mock_helpers.dart';

CandidatosEnMemoria _repo() => CandidatosEnMemoria(latencia: Duration.zero);

void tamano(WidgetTester tester, Size s) {
  tester.view.physicalSize = s;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

const _escritorio = Size(1400, 1000);
const _celular = Size(390, 844);

Future<void> _abrirDetalle(WidgetTester tester, String id, {ArchivosFalsos? archivos}) async {
  await tester.pumpWidget(MaterialApp(
    home: CandidatoDetallePage(
      repositorio: _repo(),
      candidatoId: id,
      archivos: archivos ?? ArchivosFalsos(),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  group('S8-4 · datos', () {
    test('la lista viene de mayor a menor puntaje', () async {
      final lista = await _repo().listar(CandidatosEnMemoria.convocatoriaEjemplo);
      expect(lista.map((c) => c.puntaje), [92, 71, 58, 40]);
      expect(lista.where((c) => c.cumpleMinimos == false), hasLength(2));
    });

    test('los puntos de cada requisito suman el puntaje y los pesos suman 100', () async {
      final repo = _repo();
      for (final r in await repo.listar(CandidatosEnMemoria.convocatoriaEjemplo)) {
        final e = (await repo.obtener(r.id)).evaluacion!;
        expect(e.criterios.fold<double>(0, (s, c) => s + c.puntos), e.puntaje, reason: r.nombreCompleto);
        expect(e.criterios.fold<double>(0, (s, c) => s + c.peso), 100, reason: r.nombreCompleto);
      }
    });

    test('nadie queda descartado por la IA: no cumplir un mínimo no cambia la decisión', () async {
      final c = await _repo().obtener('cand-004');
      expect(c.evaluacion!.cumpleMinimos, isFalse);
      expect(c.evaluacion!.minimosNoCumplidos, 1);
      expect(c.decision, DecisionGdh.pendiente);
    });

    test('el CV de ejemplo se descarga como PDF', () async {
      final bytes = await _repo().descargarCv('cand-001');
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });

    test('lee el contrato JSON del backend', () {
      final c = CandidatosJson.candidatoDesde({
        'id': 'x1',
        'codigo': 'POST-2026-0200',
        'convocatoria_id': 'c-9',
        'puesto': 'Analista',
        'nombres': 'Ana',
        'apellidos': 'Quispe',
        'email': 'ana@correo.test',
        'telefono': '987654321',
        'tipo_documento': 'DNI',
        'numero_documento': '12345678',
        'cv_nombre': 'cv.pdf',
        'decision': 'no_pasa',
        'respuestas': [
          {'pregunta': '¿Turno?', 'respuesta': 'Mañana'},
        ],
        'cv_estructurado': {
          'experiencia': [
            {'cargo': 'Redactora', 'empresa': 'Agencia', 'periodo': '2 años'},
          ],
          'conocimientos': ['SEO'],
        },
        'evaluacion': {
          'puntaje': 75.4,
          'rubrica_version': 'r1',
          'alertas': ['Texto oculto ignorado'],
          'criterios': [
            {
              'requisito': 'Bachiller',
              'tipo': 'minimo',
              'resultado': 'cumple',
              'puntos': 25,
              'peso': 25,
              'explicacion': 'Tiene bachiller.',
              'evidencia': 'Bachiller en Comunicación',
            },
            {
              'requisito': 'SEO',
              'tipo': 'deseable',
              'resultado': 'parcial',
              'puntos': 10.5,
              'peso': 30,
              'explicacion': 'Básico.',
            },
          ],
        },
      });
      expect(c.decision, DecisionGdh.noPasa);
      expect(c.respuestas.single.respuesta, 'Mañana');
      expect(c.cv!.experiencia.single.cargo, 'Redactora');
      final e = c.evaluacion!;
      expect(e.puntaje, 75);
      expect(e.minimos.single.resultado, ResultadoCriterio.cumple);
      expect(e.deseables.single.proporcion, closeTo(0.35, 0.001));
      expect(e.alertas, ['Texto oculto ignorado']);
    });
  });

  group('S8-4 · pantalla', () {
    testWidgets('escritorio: puntaje, desglose con evidencia, respuestas y CV', (tester) async {
      tamano(tester, _escritorio);
      final archivos = ArchivosFalsos();
      await _abrirDetalle(tester, 'cand-001', archivos: archivos);

      expect(find.text('Ana María Quispe Torres'), findsWidgets);
      expect(find.text('92 de 100'), findsOneWidget);
      expect(find.text('Cumple todos los requisitos mínimos.'), findsOneWidget);
      expect(find.text('Requisitos mínimos'), findsOneWidget);
      expect(find.text('Requisitos deseables'), findsOneWidget);
      expect(find.text('25 / 25 pts'), findsNWidgets(2));
      expect(find.text('12 / 20 pts'), findsOneWidget);
      expect(find.textContaining('Agencia Norte Digital (Mar 2022'), findsOneWidget);
      expect(find.text('Respuestas a las preguntas del puesto'), findsOneWidget);

      await tester.tap(find.text('Descargar'));
      await tester.pumpAndSettle();
      expect(archivos.guardados, ['CV_Ana_Quispe.pdf']);
      expect(find.text('CV descargado: CV_Ana_Quispe.pdf'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('muestra las alertas: texto oculto en el CV y mínimo no cumplido', (tester) async {
      tamano(tester, _escritorio);
      await _abrirDetalle(tester, 'cand-004');

      expect(find.text('40 de 100'), findsOneWidget);
      expect(find.text('No cumple 1 requisito mínimo.'), findsOneWidget);
      expect(find.textContaining('El CV tenía texto oculto'), findsOneWidget);
      expect(find.text('No cumple'), findsOneWidget);
      expect(find.text('Pendiente de revisión'), findsWidgets);
    });

    testWidgets('candidato ya revisado: muestra la decisión de GDH con su comentario',
        (tester) async {
      tamano(tester, _escritorio);
      await _abrirDetalle(tester, 'cand-002');
      expect(find.text('Pasa'), findsWidgets);
      expect(find.textContaining('Validar SEO en la entrevista'), findsOneWidget);
    });

    testWidgets('celular: todo en una columna, sin desbordes', (tester) async {
      tamano(tester, _celular);
      await _abrirDetalle(tester, 'cand-003');
      expect(find.text('58 de 100'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.scrollUntilVisible(
        find.text('Datos del postulante'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Datos del postulante'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('S8-4 · en la app', () {
    testWidgets('GDH llega al detalle desde la convocatoria publicada', (tester) async {
      tamano(tester, _escritorio);
      await tester.pumpWidget(HubItacaApp(entorno: entornoDePrueba()));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextFormField, 'Correo'), 'analista@grupoitaca.test');
      await tester.enterText(find.widgetWithText(TextFormField, 'Contraseña'), passwordDemo);
      await tester.tap(find.text('Ingresar'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Convocatorias').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Analista de Contenidos'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ver postulantes'));
      await tester.pumpAndSettle();
      expect(find.text('Postulantes · Analista de Contenidos'), findsOneWidget);
      expect(find.text('Ana María Quispe Torres'), findsOneWidget);

      await tester.tap(find.text('Ana María Quispe Torres'));
      await tester.pumpAndSettle();
      expect(find.text('92 de 100'), findsOneWidget);
    });

    testWidgets('el gerente no ve "Ver postulantes"', (tester) async {
      tamano(tester, _escritorio);
      await tester.pumpWidget(HubItacaApp(entorno: entornoDePrueba()));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextFormField, 'Correo'), 'gerente@grupoitaca.test');
      await tester.enterText(find.widgetWithText(TextFormField, 'Contraseña'), passwordDemo);
      await tester.tap(find.text('Ingresar'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Convocatorias').first);
      await tester.pumpAndSettle();
      final publicada = find.text('Analista de Contenidos');
      if (publicada.evaluate().isNotEmpty) {
        await tester.tap(publicada);
        await tester.pumpAndSettle();
      }
      expect(find.text('Ver postulantes'), findsNothing);
    });
  });
}
