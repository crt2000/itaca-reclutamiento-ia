import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_mof/features/org_chart/data/mock/org_mock_api.dart';
import 'package:root_crew_mof/features/org_chart/data/repositories/org_chart_repository_impl.dart';
import 'package:root_crew_mof/features/recruitment/data/solicitudes_json.dart';
import 'package:root_crew_mof/features/recruitment/data/solicitudes_repository_memoria.dart';
import 'package:root_crew_mof/features/recruitment/domain/solicitud_personal.dart';
import 'package:root_crew_mof/features/recruitment/presentation/mis_solicitudes_page.dart';
import 'package:root_crew_mof/features/recruitment/presentation/solicitar_personal_page.dart';

final _hoy = DateTime(2026, 12, 10);

NuevaSolicitud _valida({
  int? puestoId = 3,
  String motivo = 'Reemplazo por renuncia de la titular.',
  int? cantidad = 1,
  DateTime? fecha,
  bool tieneMof = true,
}) =>
    NuevaSolicitud(
      puestoId: puestoId,
      motivo: motivo,
      cantidad: cantidad,
      fechaRequerida: fecha ?? DateTime(2027, 1, 15),
      puestoTieneMof: tieneMof,
    );

void main() {
  group('S6-N3 · validación', () {
    test('una solicitud completa no tiene errores', () {
      expect(validarSolicitud(_valida(), hoy: _hoy), isEmpty);
    });

    test('marca puesto, motivo, cantidad y fecha', () {
      final e = validarSolicitud(
        const NuevaSolicitud(puestoId: null, motivo: 'corto', cantidad: 0, fechaRequerida: null),
        hoy: _hoy,
      );
      expect(e.keys, containsAll([
        CampoSolicitud.puesto,
        CampoSolicitud.motivo,
        CampoSolicitud.cantidad,
        CampoSolicitud.fecha,
      ]));
    });

    test('no acepta fechas pasadas ni más de 50 personas; hoy sí vale', () {
      expect(validarSolicitud(_valida(fecha: DateTime(2026, 12, 9)), hoy: _hoy),
          contains(CampoSolicitud.fecha));
      expect(validarSolicitud(_valida(fecha: _hoy), hoy: _hoy), isEmpty);
      expect(validarSolicitud(_valida(cantidad: 51), hoy: _hoy), contains(CampoSolicitud.cantidad));
    });

    test('un puesto sin MOF no se puede solicitar', () {
      expect(validarSolicitud(_valida(tieneMof: false), hoy: _hoy), contains(CampoSolicitud.puesto));
    });
  });

  group('S6-N3 · contrato JSON', () {
    test('cuerpo de POST /requerimientos', () {
      final cuerpo = SolicitudesJson.crear(
        NuevaSolicitud(
          puestoId: 3,
          motivo: '  Nueva plaza por crecimiento  ',
          cantidad: 2,
          fechaRequerida: DateTime(2027, 2, 1),
          perfilVersion: 1,
        ),
      );
      expect(cuerpo, {
        'puesto_id': 3,
        'motivo': 'Nueva plaza por crecimiento',
        'cantidad': 2,
        'fecha_requerida': '2027-02-01',
        'perfil_version': 1,
      });
    });

    test('lee una solicitud observada', () {
      final s = SolicitudesJson.solicitud({
        'id': 12,
        'puesto_id': 8,
        'puesto_nombre': 'Agente de Atención',
        'motivo': 'Campaña de verano',
        'cantidad': 3,
        'fecha_requerida': '2027-01-15',
        'estado': 'observada',
        'comentario_gdh': 'Indica la duración.',
      });
      expect(s.estado, EstadoSolicitud.observada);
      expect(s.fechaRequerida, DateTime(2027, 1, 15));
      expect(s.comentarioGdh, 'Indica la duración.');
    });
  });

  group('S6-N3 · pantalla', () {
    Future<(OrgChartRepositoryImpl, SolicitudesRepositoryMemoria)> repos(WidgetTester t) async {
      final seed = await t.runAsync(() => File(OrgMockApi.rutaSeed).readAsString());
      return (
        OrgChartRepositoryImpl(OrgMockApi(cargarSeed: () async => seed!, latencia: Duration.zero)),
        SolicitudesRepositoryMemoria(solicitante: 'Gerente Demo', latencia: Duration.zero),
      );
    }

    testWidgets('escritorio: con el puesto ya elegido muestra su perfil y envía la solicitud',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final (puestos, solicitudes) = await repos(tester);

      SolicitudPersonal? resultado;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async {
                    resultado = await Navigator.of(context).push<SolicitudPersonal>(
                      MaterialPageRoute(
                        builder: (_) => SolicitarPersonalPage(
                          puestos: puestos,
                          solicitudes: solicitudes,
                          puestoInicialId: 3, // Community Manager (como desde el organigrama)
                          hoy: _hoy,
                        ),
                      ),
                    );
                  },
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      // Perfil del puesto en modo lectura.
      expect(find.text('Funciones principales'), findsOneWidget);
      expect(find.text('Publicar y programar contenidos en redes sociales'), findsOneWidget);
      expect(find.byTooltip('Editar'), findsNothing);

      // Sin motivo ni fecha: muestra los errores.
      await tester.tap(find.text('Enviar solicitud'));
      await tester.pumpAndSettle();
      expect(find.text('Explica por qué necesitas el personal.'), findsOneWidget);
      expect(find.text('Elige para cuándo necesitas a la persona.'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Motivo *'),
        'Reemplazo por renuncia de la titular a fin de mes.',
      );
      await tester.tap(find.byTooltip('Una más'));
      await tester.tap(find.text('Fecha requerida *'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Enviar solicitud'));
      await tester.pumpAndSettle();

      expect(resultado, isNotNull);
      expect(resultado!.puestoNombre, 'Community Manager');
      expect(resultado!.cantidad, 2);
      expect(resultado!.estado, EstadoSolicitud.enviada);
      expect(resultado!.perfilVersion, 1);
      expect((await solicitudes.listarMias()).single.motivo, startsWith('Reemplazo'));

      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('celular: lista vacía y abre el formulario', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final (puestos, solicitudes) = await repos(tester);

      await tester.pumpWidget(
        MaterialApp(home: MisSolicitudesPage(solicitudes: solicitudes, puestos: puestos)),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Aún no has solicitado personal'), findsOneWidget);

      await tester.tap(find.text('Solicitar personal'));
      await tester.pumpAndSettle();
      expect(find.text('Puesto que necesitas cubrir *'), findsOneWidget);
      expect(find.text('Elige un puesto para ver su perfil (MOF).'), findsNothing);
      expect(find.text('Enviar solicitud'), findsOneWidget);
    });

    testWidgets('mis solicitudes muestra el comentario de GDH cuando está observada',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final (puestos, _) = await repos(tester);
      final conEjemplos = SolicitudesRepositoryMemoria(
        conEjemplos: true,
        latencia: Duration.zero,
        reloj: () => _hoy,
      );

      await tester.pumpWidget(
        MaterialApp(home: MisSolicitudesPage(solicitudes: conEjemplos, puestos: puestos)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Aprobada'), findsOneWidget);
      expect(find.text('Observada'), findsOneWidget);
      expect(find.textContaining('GDH: Indica si los puestos'), findsOneWidget);
    });
  });
}
