import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_mof/core/network/api_cliente.dart';
import 'package:root_crew_mof/core/network/api_exception.dart';
import 'package:root_crew_mof/features/auth_tenant/domain/entities/rol.dart';
import 'package:root_crew_mof/features/org_chart/data/api/org_api_desde_cliente.dart';
import 'package:root_crew_mof/features/org_chart/data/mock/org_mock_api.dart';
import 'package:root_crew_mof/features/org_chart/data/repositories/org_chart_repository_impl.dart';
import 'package:root_crew_mof/features/org_chart/domain/entities/puesto.dart';
import 'package:root_crew_mof/features/org_chart/domain/errors/org_exception.dart';
import 'package:root_crew_mof/features/org_chart/presentation/pages/puestos_page.dart';
import 'package:root_crew_mof/features/org_chart/presentation/permisos_puestos.dart';

/// Cliente HTTP falso: responde con [respuesta] o lanza [error], y guarda la última ruta.
class _ClienteFalso implements ApiCliente {
  _ClienteFalso({this.respuesta, this.error});

  final Object? respuesta;
  final ApiException? error;
  String? ultimaRuta;
  Object? ultimoCuerpo;

  Future<dynamic> _responder(String ruta, [Object? cuerpo]) async {
    ultimaRuta = ruta;
    ultimoCuerpo = cuerpo;
    if (error != null) throw error!;
    return respuesta;
  }

  @override
  Future<dynamic> get(String ruta, {Map<String, dynamic>? query}) => _responder(ruta);

  @override
  Future<dynamic> post(String ruta, {Object? body}) => _responder(ruta, body);

  @override
  Future<dynamic> patch(String ruta, {Object? body}) => _responder(ruta, body);

  @override
  Future<dynamic> put(String ruta, {Object? body}) => _responder(ruta, body);

  @override
  Future<void> delete(String ruta) async {
    await _responder(ruta);
  }

  @override
  Future<dynamic> subirArchivo(
    String ruta, {
    required String nombreArchivo,
    required Uint8List bytes,
    String campo = 'archivo',
  }) =>
      _responder(ruta);

  @override
  Future<Uint8List> descargar(String ruta, {Map<String, dynamic>? query}) async => Uint8List(0);
}

void main() {
  group('S6-A5 · errores del backend', () {
    test('lee el formato {"error": {"mensaje"}} y conserva el código', () async {
      final cliente = _ClienteFalso(
        error: ApiException.desdeRespuesta(422, {
          'error': {'codigo': 'validacion', 'mensaje': 'Un puesto no puede reportarse a sí mismo.'},
        }),
      );
      final repo = OrgChartRepositoryImpl(OrgApiDesdeCliente(cliente));
      await expectLater(
        repo.obtenerPuesto(1),
        throwsA(
          isA<OrgException>()
              .having((e) => e.codigo, 'codigo', 422)
              .having((e) => e.mensaje, 'mensaje', 'Un puesto no puede reportarse a sí mismo.'),
        ),
      );
    });

    test('sin permiso (403) llega como OrgException con su mensaje', () async {
      final cliente = _ClienteFalso(error: ApiException.desdeRespuesta(403, null));
      final repo = OrgChartRepositoryImpl(OrgApiDesdeCliente(cliente));
      await expectLater(
        repo.eliminarPuesto(5),
        throwsA(isA<OrgException>().having((e) => e.codigo, 'codigo', 403)),
      );
    });

    test('crear un puesto usa la ruta del contrato de Dandy', () async {
      final cliente = _ClienteFalso(respuesta: {
        'id': 7,
        'codigo': 'P0007',
        'nombre': 'Analista',
        'area_id': 1,
        'area_nombre': 'Marketing',
        'estado': 'activo',
        'tiene_mof': false,
        'mof': null,
        'procesos': <Object>[],
      });
      final repo = OrgChartRepositoryImpl(OrgApiDesdeCliente(cliente));
      final p = await repo.crearPuesto(const PuestoInput(nombre: 'Analista', areaId: 1));
      expect(cliente.ultimaRuta, '/api/v1/org/puestos');
      expect((cliente.ultimoCuerpo! as Map)['nombre'], 'Analista');
      expect(p.codigo, 'P0007');
    });
  });

  group('S6-A5 · permisos por rol', () {
    test('solo Admin de Empresa y Analista GDH editan puestos', () {
      expect(puedeEditarPuestos(Rol.adminEmpresa), isTrue);
      expect(puedeEditarPuestos(Rol.analistaGdh), isTrue);
      expect(puedeEditarPuestos(Rol.gerenteUnidad), isFalse);
      expect(puedeEditarPuestos(Rol.postulante), isFalse);
      expect(puedeEditarPuestos(Rol.superadmin), isFalse);
    });

    testWidgets('el gerente ve los puestos pero no puede crear, editar ni eliminar',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final seed = await tester.runAsync(() => File(OrgMockApi.rutaSeed).readAsString());
      final repo = OrgChartRepositoryImpl(
        OrgMockApi(cargarSeed: () async => seed!, latencia: Duration.zero),
      );
      await tester.pumpWidget(
        MaterialApp(home: PuestosPage(repositorio: repo, puedeEditar: false)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Jefe de Marketing'), findsOneWidget);
      expect(find.text('Nuevo puesto'), findsNothing);

      await tester.tap(find.text('Jefe de Marketing'));
      await tester.pumpAndSettle();
      expect(find.text('Funciones principales'), findsOneWidget);
      expect(find.byTooltip('Editar'), findsNothing);
      expect(find.byTooltip('Eliminar'), findsNothing);
    });
  });
}
