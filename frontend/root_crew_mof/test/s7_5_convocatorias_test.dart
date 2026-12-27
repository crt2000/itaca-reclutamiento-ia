import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_mof/core/network/api_exception.dart';
import 'package:root_crew_mof/features/auth_tenant/domain/entities/rol.dart';
import 'package:root_crew_mof/features/convocatorias/data/convocatorias_json.dart';
import 'package:root_crew_mof/features/convocatorias/data/convocatorias_repository_memoria.dart';
import 'package:root_crew_mof/features/convocatorias/domain/convocatoria.dart';
import 'package:root_crew_mof/features/convocatorias/presentation/convocatorias_page.dart';

Matcher apiError(int codigo) =>
    throwsA(isA<ApiException>().having((e) => e.codigo, 'codigo', codigo));

ConvocatoriasRepositoryMemoria repoNuevo() =>
    ConvocatoriasRepositoryMemoria(latencia: Duration.zero);

Future<void> abrir(
  WidgetTester tester,
  ConvocatoriasRepositoryMemoria repo, {
  required bool gdh,
  Size tamano = const Size(1200, 1600),
}) async {
  tester.view.physicalSize = tamano;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    home: ConvocatoriasPage(repositorio: repo, puedeGestionar: gdh),
  ));
  await tester.pumpAndSettle();
}

Future<void> abrirDetalle(WidgetTester tester, String puesto) async {
  await tester.tap(find.text(puesto));
  await tester.pumpAndSettle();
}

void main() {
  group('permisos del menú', () {
    test('solo GDH y gerente ven Convocatorias', () {
      expect(Permisos.puedeVer(Rol.analistaGdh, Modulo.convocatorias), isTrue);
      expect(Permisos.puedeVer(Rol.gerenteUnidad, Modulo.convocatorias), isTrue);
      expect(Permisos.puedeVer(Rol.adminEmpresa, Modulo.convocatorias), isFalse);
      expect(Permisos.puedeVer(Rol.superadmin, Modulo.convocatorias), isFalse);
      expect(Permisos.puedeVer(Rol.postulante, Modulo.convocatorias), isFalse);
    });
  });

  group('contrato JSON', () {
    test('lee una convocatoria del backend (id UUID en texto)', () {
      final c = ConvocatoriasJson.convocatoria({
        'id': '4b8c8ec0-a41c-47bd-aed1-cd05d58104fd',
        'requerimiento_id': '99422b30-f662-4f18-ae60-f0629bcd97ba',
        'puesto_nombre': 'Diseñador Gráfico',
        'estado': 'en_revision',
        'titulo': 'Diseñador Gráfico – Diseño y Contenido',
        'texto_redes': 'Texto para redes',
        'texto_bolsa': 'Texto para bolsa',
        'cantidad': 2,
        'fecha_requerida': '2027-01-09',
        'perfil_version': 1,
        'perfil_actual_version': 2,
        'perfil_desactualizado': true,
        'generador': 'plantilla',
        'editado': true,
        'comentario_revision': null,
      });
      expect(c.id, '4b8c8ec0-a41c-47bd-aed1-cd05d58104fd');
      expect(c.estado, EstadoConvocatoria.enRevision);
      expect(c.cantidad, 2);
      expect(c.fechaRequerida, DateTime(2027, 1, 9));
      expect(c.perfilDesactualizado, isTrue);
      expect(c.editado, isTrue);
      expect(c.comentarioRevision, isNull);
    });

    test('PATCH envía solo lo que cambió; publicar solo manda perfil_revisado si hace falta', () {
      expect(ConvocatoriasJson.editar(titulo: 'Nuevo título'), {'titulo': 'Nuevo título'});
      expect(ConvocatoriasJson.editar(textoRedes: 'a', textoBolsa: 'b'),
          {'texto_redes': 'a', 'texto_bolsa': 'b'});
      expect(ConvocatoriasJson.devolver('  Falta fecha  '),
          {'comentario_revision': 'Falta fecha'});
      expect(ConvocatoriasJson.publicar(perfilRevisado: true), {'perfil_revisado': true});
      expect(ConvocatoriasJson.publicar(perfilRevisado: false), isNull);
    });
  });

  group('reglas del repositorio de ejemplo', () {
    test('flujo completo: borrador → revisión → publicada, y publicada es final', () async {
      final repo = repoNuevo();
      var c = await repo.enviarRevision('c-001');
      expect(c.estado, EstadoConvocatoria.enRevision);
      c = await repo.publicar('c-001');
      expect(c.estado, EstadoConvocatoria.publicada);
      expect(c.publicadaEn, isNotNull);
      expect(repo.editar('c-001', titulo: 'Otro título nuevo'), apiError(409));
      expect(repo.regenerar('c-001'), apiError(409));
      expect(repo.devolver('c-001', comentario: 'x'), apiError(409));
    });

    test('devolver exige comentario (422) y deja el comentario en el borrador', () async {
      final repo = repoNuevo();
      expect(repo.devolver('c-002', comentario: '   '), apiError(422));
      final c = await repo.devolver('c-002', comentario: 'Falta la fecha de cierre.');
      expect(c.estado, EstadoConvocatoria.borrador);
      expect(c.comentarioRevision, 'Falta la fecha de cierre.');
    });

    test('con perfil desactualizado, publicar exige confirmar (409)', () async {
      final repo = repoNuevo();
      expect(repo.publicar('c-003'), apiError(409));
      final c = await repo.publicar('c-003', perfilRevisado: true);
      expect(c.estado, EstadoConvocatoria.publicada);
    });

    test('editar valida largos (422), marca editada y regenerar solo en borrador', () async {
      final repo = repoNuevo();
      expect(repo.editar('c-001', titulo: 'abc'), apiError(422));
      expect(repo.editar('c-001', textoRedes: 'muy corto'), apiError(422));
      final c = await repo.editar('c-001', titulo: 'Community Manager – Nuevo título');
      expect(c.editado, isTrue);
      expect(c.titulo, 'Community Manager – Nuevo título');
      final r = await repo.regenerar('c-001');
      expect(r.editado, isFalse);
      expect(repo.regenerar('c-002'), apiError(409));
    });

    test('una convocatoria que no existe da 404; el filtro por estado funciona', () async {
      final repo = repoNuevo();
      expect(repo.enviarRevision('no-existe'), apiError(404));
      final publicadas = await repo.listar(estado: EstadoConvocatoria.publicada);
      expect(publicadas.map((c) => c.id), ['c-004']);
    });
  });

  group('bandeja', () {
    testWidgets('lista las convocatorias y filtra por estado', (tester) async {
      await abrir(tester, repoNuevo(), gdh: true);
      expect(find.text('Community Manager'), findsOneWidget);
      expect(find.text('Diseñador Gráfico'), findsOneWidget);
      expect(find.text('Analista de Contenidos'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Publicadas'));
      await tester.pumpAndSettle();
      expect(find.text('Analista de Contenidos'), findsOneWidget);
      expect(find.text('Community Manager'), findsNothing);
    });

    testWidgets('avisa en la lista cuando el perfil cambió', (tester) async {
      await abrir(tester, repoNuevo(), gdh: true);
      expect(
        find.text('El perfil del puesto cambió: revísalo antes de publicar.'),
        findsOneWidget,
      );
    });

    testWidgets('GDH ve las acciones según el estado', (tester) async {
      await abrir(tester, repoNuevo(), gdh: true);
      await abrirDetalle(tester, 'Community Manager'); // borrador
      expect(find.text('Editar'), findsOneWidget);
      expect(find.text('Regenerar'), findsOneWidget);
      expect(find.text('Enviar a revisión'), findsOneWidget);
      expect(find.text('Publicar'), findsNothing);
    });

    testWidgets('GDH en revisión: puede devolver y publicar', (tester) async {
      await abrir(tester, repoNuevo(), gdh: true);
      await abrirDetalle(tester, 'Diseñador Gráfico'); // en revisión
      expect(find.text('Devolver'), findsOneWidget);
      expect(find.text('Publicar'), findsOneWidget);
      expect(find.text('Enviar a revisión'), findsNothing);
    });

    testWidgets('el gerente solo consulta: sin botones de acción', (tester) async {
      await abrir(tester, repoNuevo(), gdh: false);
      await abrirDetalle(tester, 'Diseñador Gráfico');
      expect(find.text('Editar'), findsNothing);
      expect(find.text('Devolver'), findsNothing);
      expect(find.text('Publicar'), findsNothing);
      expect(find.text('Solo consulta: GDH edita y publica las convocatorias.'),
          findsOneWidget);
      // Sí puede copiar los textos.
      expect(find.text('Copiar'), findsNWidgets(2));
    });

    testWidgets('devolver sin comentario se bloquea; con comentario vuelve a borrador',
        (tester) async {
      final repo = repoNuevo();
      await abrir(tester, repo, gdh: true);
      await abrirDetalle(tester, 'Diseñador Gráfico');

      await tester.tap(find.text('Devolver'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Devolver a borrador'));
      await tester.pumpAndSettle();
      expect(find.text('El comentario es obligatorio al devolver.'), findsOneWidget);
      expect((await repo.listar(estado: EstadoConvocatoria.enRevision)).length, 2);

      await tester.enterText(find.byType(TextFormField), 'Falta la fecha de cierre.');
      await tester.tap(find.text('Devolver a borrador'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Devuelta por GDH: Falta la fecha de cierre.'),
          findsOneWidget);
      expect((await repo.listar(estado: EstadoConvocatoria.enRevision)).length, 1);
    });

    testWidgets('perfil desactualizado: aviso y confirmación antes de publicar', (tester) async {
      final repo = repoNuevo();
      await abrir(tester, repo, gdh: true);
      await abrirDetalle(tester, 'Agente de Atención');
      expect(find.textContaining('(v1 → v2)'), findsOneWidget);

      await tester.tap(find.text('Publicar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Revisé el perfil y publicar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Publicada el'), findsOneWidget);
      expect((await repo.listar(estado: EstadoConvocatoria.publicada)).length, 2);
    });

    testWidgets('copiar el texto para redes', (tester) async {
      final copiados = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform,
          (call) async {
        if (call.method == 'Clipboard.setData') {
          copiados.add((call.arguments as Map)['text'] as String);
        }
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));

      await abrir(tester, repoNuevo(), gdh: true);
      await abrirDetalle(tester, 'Diseñador Gráfico');
      await tester.tap(find.text('Copiar').first);
      await tester.pumpAndSettle();
      expect(copiados, hasLength(1));
      expect(copiados.single, contains('Diseñador Gráfico'));
      expect(find.text('Texto para redes copiado.'), findsOneWidget);
    });

    testWidgets('en celular no hay desbordes en la lista ni en el detalle', (tester) async {
      await abrir(tester, repoNuevo(), gdh: true, tamano: const Size(390, 844));
      expect(tester.takeException(), isNull);
      await abrirDetalle(tester, 'Diseñador Gráfico');
      expect(tester.takeException(), isNull);
    });
  });
}
