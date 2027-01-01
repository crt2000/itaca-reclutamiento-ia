import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_mof/app/hub_app.dart';
import 'package:root_crew_mof/core/files/servicio_archivos.dart';
import 'package:root_crew_mof/features/postulacion/data/postulacion_en_memoria.dart';
import 'package:root_crew_mof/features/postulacion/data/postulacion_json.dart';
import 'package:root_crew_mof/features/postulacion/domain/oferta_publica.dart';
import 'package:root_crew_mof/features/postulacion/domain/postulacion.dart';
import 'package:root_crew_mof/features/postulacion/domain/postulacion_repository.dart';
import 'package:root_crew_mof/features/postulacion/domain/validaciones_postulacion.dart';
import 'package:root_crew_mof/features/postulacion/presentation/ofertas_page.dart';
import 'package:root_crew_mof/features/seguimiento/domain/seguimiento.dart';

import 'helpers/mock_helpers.dart';

final _pdf = Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D, 0x31, 0x2E, 0x37, 1, 2, 3]);
final _docx = Uint8List.fromList([0x50, 0x4B, 0x03, 0x04, 0x14, 0x00, 1, 2, 3]);
final _reloj = DateTime(2026, 12, 27, 10, 30);

const _datosOk = DatosPostulante(
  nombres: 'Ana María',
  apellidos: 'Quispe Torres',
  numeroDocumento: '12345678',
  email: 'ana@correo.com',
  telefono: '987 654 321',
  ciudad: 'Piura',
);

NuevaPostulacion _postulacion({
  bool consentimiento = true,
  ArchivoCv? cv,
  DatosPostulante datos = _datosOk,
  Map<String, String>? respuestas,
}) =>
    NuevaPostulacion(
      ofertaId: 'c-004',
      datos: datos,
      cv: cv ?? ArchivoCv(nombre: 'cv.pdf', bytes: _pdf),
      respuestas: respuestas ??
          const {'p-1': 'si', 'p-2': '1 a 2 años', 'p-3': 'La campaña de verano de Marketing.'},
      consentimientoAceptado: consentimiento,
      consentimientoVersion: PostulacionEnMemoria.consentimiento.version,
      fuente: 'linkedin',
    );

PostulacionEnMemoria _repo({void Function(ConfirmacionPostulacion)? alRegistrar}) =>
    PostulacionEnMemoria(latencia: Duration.zero, reloj: () => _reloj, alRegistrar: alRegistrar);

Matcher _error(int codigo) =>
    throwsA(isA<PostulacionException>().having((e) => e.codigo, 'codigo', codigo));

void main() {
  group('S7-3 · validaciones', () {
    test('datos completos no tienen errores', () {
      expect(validarDatos(_datosOk), isEmpty);
    });

    test('marca los campos obligatorios y el DNI de 8 dígitos', () {
      final e = validarDatos(const DatosPostulante(numeroDocumento: '1234', email: 'ana@'));
      expect(e.keys, containsAll([
        CampoPostulante.nombres,
        CampoPostulante.apellidos,
        CampoPostulante.documento,
        CampoPostulante.email,
        CampoPostulante.telefono,
      ]));
      expect(e[CampoPostulante.documento], 'El DNI tiene 8 números.');
    });

    test('el CV se valida por su tipo real, no solo por la extensión', () {
      expect(validarCv(ArchivoCv(nombre: 'cv.pdf', bytes: _pdf)), isNull);
      expect(validarCv(ArchivoCv(nombre: 'cv.docx', bytes: _docx)), isNull);
      expect(validarCv(null), isNotNull);
      expect(validarCv(ArchivoCv(nombre: 'cv.exe', bytes: _pdf)), contains('PDF o Word'));
      // Un .exe renombrado a .pdf no pasa.
      expect(
        validarCv(ArchivoCv(nombre: 'cv.pdf', bytes: Uint8List.fromList([0x4D, 0x5A, 0, 0]))),
        contains('no es un PDF válido'),
      );
      expect(
        validarCv(ArchivoCv(nombre: 'cv.pdf', bytes: Uint8List(maxBytesCv + 1)..setAll(0, _pdf))),
        contains('máximo es 5 MB'),
      );
    });

    test('preguntas obligatorias y consentimiento', () {
      const preguntas = [
        PreguntaPostulacion(id: 'a', texto: '¿Sí o no?', tipo: TipoPregunta.siNo),
        PreguntaPostulacion(id: 'b', texto: 'Opcional', obligatoria: false),
      ];
      expect(validarRespuestas(preguntas, const {}).keys, [CampoPostulante.pregunta('a')]);
      expect(validarRespuestas(preguntas, const {'a': 'no'}), isEmpty);
      expect(validarConsentimiento(false), isNotNull);
      expect(validarConsentimiento(true), isNull);
    });
  });

  group('S7-3 · reglas del backend (datos de ejemplo)', () {
    test('postula, devuelve el código y lo registra para el seguimiento', () async {
      ConfirmacionPostulacion? registrada;
      final repo = _repo(alRegistrar: (c) => registrada = c);
      final c = await repo.postular(_postulacion());
      expect(c.codigo, 'POST-2026-0101');
      expect(c.puesto, 'Analista de Contenidos');
      expect(c.email, 'ana@correo.com');
      expect(registrada?.codigo, c.codigo);
      expect(repo.recibidas.single.fuente, 'linkedin');
    });

    test('sin consentimiento se rechaza (422)', () async {
      expect(_repo().postular(_postulacion(consentimiento: false)), _error(422));
    });

    test('un archivo falso se rechaza (422)', () async {
      final falso = ArchivoCv(nombre: 'cv.pdf', bytes: Uint8List.fromList([1, 2, 3, 4, 5]));
      expect(_repo().postular(_postulacion(cv: falso)), _error(422));
    });

    test('faltan respuestas obligatorias (422)', () async {
      expect(_repo().postular(_postulacion(respuestas: const {})), _error(422));
    });

    test('el mismo documento no postula dos veces a la misma convocatoria (409)', () async {
      final repo = _repo();
      await repo.postular(_postulacion());
      expect(repo.postular(_postulacion()), _error(409));
    });

    test('convocatoria inexistente (404)', () async {
      expect(_repo().oferta('no-existe'), _error(404));
    });

    test('el JSON de "datos" sigue el contrato', () {
      final j = PostulacionJson.datos(_postulacion());
      expect(j['tipo_documento'], 'dni');
      expect(j['telefono'], '987654321');
      expect(j['consentimiento'], {'aceptado': true, 'version': '2026-12-v1'});
      expect(j['respuestas'], contains(equals({'pregunta_id': 'p-1', 'respuesta': 'si'})));
      expect(j['fuente'], 'linkedin');
    });

    test('lee una oferta de la API con sus preguntas y consentimiento', () {
      final o = PostulacionJson.ofertaDesde({
        'id': 'c-9',
        'puesto': 'Analista',
        'empresa': 'Grupo Ítaca',
        'descripcion': 'Texto',
        'preguntas': [
          {'id': 'p', 'texto': '¿Turno?', 'tipo': 'opcion_multiple', 'opciones': ['Mañana', 'Tarde']},
        ],
        'consentimiento': {'version': 'v2', 'texto': 'Ley 29733'},
      });
      expect(o.preguntas.single.tipo, TipoPregunta.opcionMultiple);
      expect(o.preguntas.single.opciones, ['Mañana', 'Tarde']);
      expect(o.consentimiento.version, 'v2');
    });
  });

  group('S7-3 · pantallas (celular)', () {
    Future<void> celular(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
    }

    testWidgets('postulación completa desde el celular hasta el código', (tester) async {
      await celular(tester);
      final archivos = ArchivosFalsos(elegido: ArchivoElegido(nombre: 'Mi_CV.pdf', bytes: _pdf));
      String? codigoSeguido;
      await tester.pumpWidget(MaterialApp(
        home: OfertasPage(
          repositorio: _repo(),
          archivos: archivos,
          alSeguirPostulacion: (c) => codigoSeguido = c,
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Convocatorias abiertas'), findsOneWidget);
      await tester.tap(find.text('Analista de Contenidos'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('Postular toma unos 5 minutos'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Postular toma unos 5 minutos'), findsOneWidget);
      await tester.tap(find.text('Postular'));
      await tester.pumpAndSettle();

      // Paso 1: no avanza vacío.
      expect(find.text('Paso 1 de 4'), findsOneWidget);
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      expect(find.text('Escribe tus nombres.'), findsOneWidget);
      expect(find.text('Paso 1 de 4'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextField, 'Nombres *'), 'Ana María');
      await tester.enterText(find.widgetWithText(TextField, 'Apellidos *'), 'Quispe Torres');
      await tester.enterText(find.widgetWithText(TextField, 'Número de documento *'), '12345678');
      await tester.enterText(find.widgetWithText(TextField, 'Correo *'), 'ana@correo.com');
      await tester.enterText(find.widgetWithText(TextField, 'Celular *'), '987654321');
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();

      // Paso 2: CV.
      expect(find.text('Paso 2 de 4'), findsOneWidget);
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();
      expect(find.text('Sube tu CV en PDF o Word (.docx).'), findsOneWidget);
      await tester.tap(find.text('Elegir archivo'));
      await tester.pumpAndSettle();
      expect(find.text('Mi_CV.pdf'), findsOneWidget);
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();

      // Paso 3: preguntas del puesto.
      expect(find.text('Paso 3 de 4'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Sí'));
      await tester.tap(find.widgetWithText(ChoiceChip, '1 a 2 años'));
      await tester.enterText(find.byType(TextField).first, 'La campaña de verano de Marketing.');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();

      // Paso 4: sin consentimiento no se envía.
      expect(find.text('Paso 4 de 4'), findsOneWidget);
      await tester.tap(find.text('Enviar postulación'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byType(CheckboxListTile),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Para postular debes aceptar el tratamiento de tus datos.'), findsOneWidget);

      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enviar postulación'));
      await tester.pumpAndSettle();

      expect(find.text('¡Listo! Recibimos tu postulación'), findsOneWidget);
      expect(find.text('POST-2026-0101'), findsOneWidget);
      await tester.tap(find.text('Seguir mi postulación'));
      expect(codigoSeguido, 'POST-2026-0101');
    });

    testWidgets('desde el login se llega al portal y el código aparece en el seguimiento',
        (tester) async {
      await celular(tester);
      final entorno = entornoDePrueba();
      await tester.pumpWidget(HubItacaApp(entorno: entorno));
      await tester.pumpAndSettle();

      final enlace = find.text('¿Buscas empleo? Mira las convocatorias y postula');
      await tester.ensureVisible(enlace);
      await tester.tap(enlace);
      await tester.pumpAndSettle();
      expect(find.text('Trabaja con nosotros'), findsOneWidget);

      // Lo que se postula en el portal lo encuentra el seguimiento de Edu (S7-4).
      final confirmacion = await tester.runAsync(() => entorno.postulacion.postular(_postulacion()));
      final seguimiento = await tester.runAsync(() => entorno.seguimiento.consultar(confirmacion!.codigo));
      expect(seguimiento!.etapa, EtapaPostulacion.recibida);
      expect(seguimiento.puesto, 'Analista de Contenidos');
    });
  });
}
