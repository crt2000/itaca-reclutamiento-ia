import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_mof/app/hub_app.dart';
import 'package:root_crew_mof/core/network/api_exception.dart';
import 'package:root_crew_mof/features/candidatos/data/candidatos_en_memoria.dart';
import 'package:root_crew_mof/features/candidatos/domain/candidato.dart';
import 'package:root_crew_mof/features/informes/data/informes_en_memoria.dart';
import 'package:root_crew_mof/features/informes/data/informes_json.dart';
import 'package:root_crew_mof/features/informes/data/pdf_informe.dart';
import 'package:root_crew_mof/features/informes/domain/armar_informe.dart';
import 'package:root_crew_mof/features/informes/domain/informe_candidato.dart';
import 'package:root_crew_mof/features/informes/presentation/informe_candidato_page.dart';

import 'helpers/mock_helpers.dart';

final _ahora = DateTime(2026, 12, 28, 9, 30);

InformesEnMemoria _repo() =>
    InformesEnMemoria(CandidatosEnMemoria(latencia: Duration.zero), reloj: () => _ahora);

void tamano(WidgetTester tester, Size s) {
  tester.view.physicalSize = s;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> _abrir(WidgetTester tester, String id, {ArchivosFalsos? archivos}) async {
  await tester.pumpWidget(MaterialApp(
    home: InformeCandidatoPage(
      repositorio: _repo(),
      candidatoId: id,
      archivos: archivos ?? ArchivosFalsos(),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  group('S9-4 · cómo se arma el informe', () {
    test('Ana (92, cumple mínimos): alta correspondencia, 3 fortalezas y 1 punto a explorar',
        () async {
      final i = await _repo().obtener('cand-001');
      expect(i.nivel, NivelCorrespondencia.alto);
      expect(i.puntaje, 92);
      expect(i.minimosCumplidos, 2);
      expect(i.fortalezas.map((f) => f.titulo), [
        'Bachiller en Comunicación o Periodismo',
        '2 años en redacción de contenidos',
        'Conocimientos de SEO',
      ]);
      expect(i.aspectosAExplorar, hasLength(1));
      expect(i.aspectosAExplorar.single.tema, contains('herramientas de diseño'));
      expect(i.aspectosAExplorar.single.preguntaSugerida, contains('caso concreto'));
      expect(i.nombreArchivoPdf, 'Informe_Quispe_POST-2026-0011.pdf');
      expect(i.generadoEn, _ahora);
    });

    test('Jorge (no cumple un mínimo): baja correspondencia y el mínimo va primero', () async {
      final i = await _repo().obtener('cand-004');
      expect(i.nivel, NivelCorrespondencia.bajo);
      expect(i.aspectosAExplorar, hasLength(3));
      expect(i.aspectosAExplorar.first.tema, 'Bachiller en Comunicación o Periodismo');
      expect(i.aspectosAExplorar.first.preguntaSugerida, startsWith('El puesto pide'));
      expect(i.alertas.any((a) => a.contains('texto oculto')), isTrue);
    });

    test('nivel: sin un mínimo es bajo aunque sume puntos; umbrales 80 y 60', () {
      expect(ArmadorInforme.nivel(puntaje: 95, cumpleMinimos: false), NivelCorrespondencia.bajo);
      expect(ArmadorInforme.nivel(puntaje: 80, cumpleMinimos: true), NivelCorrespondencia.alto);
      expect(ArmadorInforme.nivel(puntaje: 79, cumpleMinimos: true), NivelCorrespondencia.medio);
      expect(ArmadorInforme.nivel(puntaje: 60, cumpleMinimos: true), NivelCorrespondencia.medio);
      expect(ArmadorInforme.nivel(puntaje: 59, cumpleMinimos: true), NivelCorrespondencia.bajo);
    });

    test('los 4 candidatos de ejemplo tienen informe y cada aspecto trae su pregunta', () async {
      final repo = _repo();
      final niveles = <NivelCorrespondencia>[];
      for (final id in ['cand-001', 'cand-002', 'cand-003', 'cand-004']) {
        final i = await repo.obtener(id);
        niveles.add(i.nivel);
        expect(i.fortalezas.length + i.aspectosAExplorar.length, i.cumplimiento.length,
            reason: 'cada requisito es fortaleza o punto a explorar');
        expect(i.aspectosAExplorar.every((a) => a.preguntaSugerida.isNotEmpty), isTrue);
      }
      expect(niveles, [
        NivelCorrespondencia.alto,
        NivelCorrespondencia.medio,
        NivelCorrespondencia.bajo,
        NivelCorrespondencia.bajo,
      ]);
    });

    test('un candidato que no existe da un error claro', () async {
      expect(() => _repo().obtener('nadie'), throwsA(isA<ApiException>()));
    });
  });

  group('S9-4 · contrato y PDF', () {
    test('lee el JSON del contrato', () {
      final i = InformesJson.informeDesde(jsonDecode('''
        {"candidato_id": "cand-9", "codigo": "POST-2026-0099", "nombre_completo": "Rosa Díaz León",
         "puesto": "Analista de Contenidos", "nivel": "medio", "puntaje": 68,
         "resumen": "Buen perfil.", "decision": "pasa",
         "cumplimiento": [{"requisito": "SEO", "tipo": "deseable", "resultado": "parcial",
                           "puntos": 15, "peso": 30, "explicacion": "Básico."}],
         "fortalezas": [{"titulo": "Redacción", "detalle": "5 años.", "evidencia": "Diario X"}],
         "aspectos_a_explorar": [{"tema": "SEO", "motivo": "Básico.", "pregunta_sugerida": "¿Un caso?"}],
         "alertas": [], "rubrica_version": "r-1", "modelo": "m-1",
         "generado_en": "2026-12-28T14:30:00Z"}
      ''') as Map<String, dynamic>);
      expect(i.nivel, NivelCorrespondencia.medio);
      expect(i.decision, DecisionGdh.pasa);
      expect(i.cumplimiento.single.resultado, ResultadoCriterio.parcial);
      expect(i.fortalezas.single.evidencia, 'Diario X');
      expect(i.aspectosAExplorar.single.preguntaSugerida, '¿Un caso?');
      expect(i.nombreArchivoPdf, 'Informe_Diaz_POST-2026-0099.pdf');
    });

    test('genera un PDF válido con las secciones del informe', () async {
      final informe = await _repo().obtener('cand-004');
      final bytes = await PdfInforme.generar(informe, comprimir: false);
      final texto = latin1.decode(bytes);
      expect(texto, startsWith('%PDF-'));
      expect(texto.trimRight(), endsWith('%%EOF'));
      // El texto puede ir como literal "(Fortalezas)" o en hexadecimal "<466F...>".
      bool aparece(String palabra) {
        final hex = palabra.codeUnits.map((c) => c.toRadixString(16).padLeft(2, '0')).join();
        final t = texto.toLowerCase();
        return texto.contains(palabra) || t.contains(hex);
      }
      for (final palabra in ['Fortalezas', 'Cumplimiento', 'Aspectos', 'Paredes', 'Pregunta']) {
        expect(aparece(palabra), isTrue, reason: palabra);
      }
      // Comprimido (lo que se descarga) también es un PDF.
      final comprimido = await _repo().descargarPdf('cand-004');
      expect(latin1.decode(comprimido.sublist(0, 5)), '%PDF-');
    });
  });

  group('S9-4 · pantalla', () {
    testWidgets('escritorio: las 4 partes del informe y descarga en PDF', (tester) async {
      tamano(tester, const Size(1400, 1000));
      final archivos = ArchivosFalsos();
      await _abrir(tester, 'cand-001', archivos: archivos);

      expect(find.text('Informe del candidato'), findsOneWidget);
      expect(find.text('Ana María Quispe Torres'), findsOneWidget);
      expect(find.text('Alta correspondencia'), findsOneWidget);
      expect(find.text('Nivel de correspondencia'), findsOneWidget);
      expect(find.text('Cumplimiento del perfil'), findsOneWidget);
      expect(find.textContaining('Mínimos cumplidos: 2 de 2'), findsOneWidget);
      expect(find.text('Fortalezas'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Aspectos a explorar en la entrevista'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Pregunta sugerida'), findsOneWidget);

      await tester.tap(find.text('Descargar PDF'));
      await tester.pumpAndSettle();
      expect(archivos.guardados, ['Informe_Quispe_POST-2026-0011.pdf']);
      expect(find.text('Informe descargado: Informe_Quispe_POST-2026-0011.pdf'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('celular: una columna, botón de descarga abajo y sin desbordes', (tester) async {
      tamano(tester, const Size(390, 844));
      final archivos = ArchivosFalsos();
      await _abrir(tester, 'cand-004', archivos: archivos);
      // Un desborde (overflow) hace fallar la prueba por sí solo.
      expect(find.text('Baja correspondencia'), findsOneWidget);
      expect(find.textContaining('texto oculto'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Aspectos a explorar en la entrevista'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.scrollUntilVisible(
        find.textContaining('El puesto pide'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byTooltip('Copiar pregunta'), findsWidgets);

      await tester.tap(find.text('Descargar PDF'));
      await tester.pumpAndSettle();
      expect(archivos.guardados, ['Informe_Paredes_POST-2026-0014.pdf']);
      await tester.pump(const Duration(seconds: 5));
    });
  });

  group('S9-4 · en la app', () {
    testWidgets('GDH abre el informe desde el detalle del candidato', (tester) async {
      tamano(tester, const Size(1400, 1000));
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
      await tester.tap(find.text('Luis Fernando Ramos Chunga'));
      await tester.pumpAndSettle();

      final boton = find.text('Ver informe');
      await tester.ensureVisible(boton);
      await tester.pumpAndSettle();
      await tester.tap(boton);
      await tester.pumpAndSettle();
      expect(find.text('Informe del candidato'), findsOneWidget);
      expect(find.text('Correspondencia media'), findsOneWidget);
      expect(find.text('Cumplimiento del perfil'), findsOneWidget);
    });
  });
}
