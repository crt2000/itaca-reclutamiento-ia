import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_mof/app/hub_app.dart';
import 'package:root_crew_mof/features/org_chart/domain/entities/area.dart';
import 'package:root_crew_mof/features/org_chart/domain/entities/pagina.dart';
import 'package:root_crew_mof/features/org_chart/domain/entities/proceso.dart';
import 'package:root_crew_mof/features/org_chart/domain/entities/puesto.dart';
import 'package:root_crew_mof/features/org_chart/domain/repositories/org_chart_repository.dart';
import 'package:root_crew_mof/features/organigrama/data/organigrama_desde_puestos.dart';
import 'package:root_crew_org_chart/features/org_chart/domain/org_models.dart';
import 'package:root_crew_org_chart/features/org_chart/presentation/org_chart_controller.dart';

import 'helpers/mock_helpers.dart';

PuestoResumen _puesto(int id, String nombre, int area, {int? jefe}) => PuestoResumen(
      id: id,
      codigo: 'P$id',
      nombre: nombre,
      areaId: area,
      areaNombre: 'Área $area',
      estado: EstadoPuesto.activo,
      tieneMof: false,
      reportaAPuestoId: jefe,
    );

const _areas = [
  Area(id: 1, nombre: 'Marketing', tipo: TipoArea.gerencia),
  Area(id: 2, nombre: 'Diseño', tipo: TipoArea.area, areaPadreId: 1),
];

/// Solo lo que usa el organigrama; el resto no se llama en estas pruebas.
class _PuestosFalsos implements OrgChartRepository {
  _PuestosFalsos(this.puestos);
  List<PuestoResumen> puestos;

  @override
  Future<List<Area>> listarAreas() async => _areas;
  @override
  Future<List<PuestoResumen>> listarTodosLosPuestos() async => puestos;
  @override
  Future<List<Proceso>> listarProcesos() => throw UnimplementedError();
  @override
  Future<Pagina<PuestoResumen>> listarPuestos(FiltroPuestos filtro) => throw UnimplementedError();
  @override
  Future<PuestoDetalle> obtenerPuesto(int id) => throw UnimplementedError();
  @override
  Future<PuestoDetalle> crearPuesto(PuestoInput datos) => throw UnimplementedError();
  @override
  Future<PuestoDetalle> actualizarPuesto(int id, PuestoInput datos) => throw UnimplementedError();
  @override
  Future<void> eliminarPuesto(int id) => throw UnimplementedError();
}

void tamano(WidgetTester tester, Size s) {
  tester.view.physicalSize = s;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> entrarAlOrganigrama(WidgetTester tester, String email, {HubItacaApp? app}) async {
  await tester.pumpWidget(app ?? HubItacaApp(entorno: entornoDePrueba()));
  await tester.pumpAndSettle();
  await tester.enterText(find.widgetWithText(TextFormField, 'Correo'), email);
  await tester.enterText(find.widgetWithText(TextFormField, 'Contraseña'), passwordDemo);
  await tester.tap(find.text('Ingresar'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Organigrama').first);
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('áreas y puestos → nodos del organigrama', () {
    test('subáreas bajo su área, jefes arriba y puestos sin jefe bajo su área', () {
      final nodos = OrganigramaDesdePuestos.construirNodos(_areas, [
        _puesto(10, 'Gerente de Marketing', 1),
        _puesto(11, 'Diseñador', 2, jefe: 10),
        _puesto(12, 'Practicante', 2, jefe: 999), // jefe inexistente
      ]);
      final padre = {for (final n in nodos) n.id: n.padreId};
      expect(padre['a1'], isNull);
      expect(padre['a2'], 'a1');
      expect(padre['p10'], 'a1');
      expect(padre['p11'], 'p10');
      expect(padre['p12'], 'a2');
    });

    test('con varias unidades raíz, la empresa queda como única cima', () {
      final nodos = OrganigramaDesdePuestos.construirNodos(
        [..._areas, const Area(id: 3, nombre: 'Finanzas', tipo: TipoArea.gerencia)],
        [_puesto(10, 'Contador', 3)],
        empresa: 'Grupo Ítaca',
      );
      expect(nodos.where((n) => n.padreId == null).map((n) => n.nombre), ['Grupo Ítaca']);
      final padre = {for (final n in nodos) n.id: n.padreId};
      expect((padre['a1'], padre['a3'], padre['p10']), ('empresa', 'empresa', 'a3'));
    });

    test('un "reporta a" circular no rompe el árbol', () {
      final nodos = OrganigramaDesdePuestos.construirNodos(_areas, [
        _puesto(10, 'A', 1, jefe: 11),
        _puesto(11, 'B', 1, jefe: 10),
      ]);
      final padre = {for (final n in nodos) n.id: n.padreId};
      expect([padre['p10'], padre['p11']], contains('a1'));
    });
  });

  group('constructor y validación', () {
    late List<CambioOrganigrama> cambios;
    late MemoriaOrganigrama memoria;
    late _PuestosFalsos puestos;

    Future<OrgChartController> abrir(RolUsuario rol) async {
      final c = OrgChartController(
        OrganigramaDesdePuestos(
          puestos,
          nombreEmpresa: 'Grupo Ítaca',
          memoria: memoria,
          alCambiar: cambios.add,
        ),
      )
        ..rol = rol
        ..usuario = 'Jorge Salazar';
      await c.cargar();
      return c;
    }

    setUp(() {
      cambios = [];
      memoria = MemoriaOrganigrama();
      puestos = _PuestosFalsos([_puesto(10, 'Gerente de Marketing', 1), _puesto(11, 'Diseñador', 2)]);
    });

    test('cada cambio queda para la auditoría con el campo que cambió', () async {
      final c = await abrir(RolUsuario.analistaGdh);
      c.agregar(tipo: TipoNodo.puesto, nombre: 'Redactor', padreId: 'a2');
      c.renombrar('p11', 'Diseñador Senior');
      c.mover('p11', 'p10');
      c.eliminar('a2'); // a2 + el Redactor
      final resumen = [for (final x in cambios) '${x.accion} ${x.entidad} ${x.campo ?? ''}'.trim()];
      expect(resumen, [
        'crear puesto',
        'editar puesto nombre',
        'editar puesto reporta_a',
        'eliminar area',
        'eliminar puesto',
      ]);
      final movido = cambios[2];
      expect((movido.valorAnterior, movido.valorNuevo), ('Diseño', 'Gerente de Marketing'));
    });

    test('el gerente valida con su nombre; un cambio posterior vuelve a borrador', () async {
      final c = await abrir(RolUsuario.gerenteUnidad);
      expect(await c.validar(), isTrue);
      expect(c.validadoPor, 'Jorge Salazar');
      c.renombrar('p10', 'Gerente Comercial');
      expect(c.estado, EstadoOrganigrama.borrador);
      final estados = [
        for (final x in cambios.where((x) => x.campo == 'estado')) '${x.valorAnterior}→${x.valorNuevo}',
      ];
      expect(estados, ['borrador→validado', 'validado→borrador']);
    });

    test('la validación se conserva para otra sesión de la empresa hasta que cambian los puestos',
        () async {
      final gerente = await abrir(RolUsuario.gerenteUnidad);
      await gerente.validar();
      final admin = await abrir(RolUsuario.adminEmpresa);
      expect(admin.estado, EstadoOrganigrama.validado);
      expect(admin.validadoPor, 'Jorge Salazar');

      puestos.puestos = [...puestos.puestos, _puesto(12, 'Analista de Datos', 1)];
      final despues = await abrir(RolUsuario.adminEmpresa);
      expect(despues.estado, EstadoOrganigrama.borrador);
      expect(despues.porId('p12'), isNotNull);
    });
  });

  group('integrado al menú con el login real', () {
    testWidgets('el gerente ve los puestos de su empresa y puede validar; queda en el historial',
        (tester) async {
      tamano(tester, const Size(1400, 900));
      await entrarAlOrganigrama(tester, 'gerente@grupoitaca.test');
      expect(tester.takeException(), isNull);
      expect(find.byType(DropdownButton<RolUsuario>), findsNothing);
      expect(find.text('Marketing'), findsWidgets);

      await tester.tap(find.text('Validar organigrama'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Se registrará a Jorge Salazar'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Validar'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('VALIDADO'), findsOneWidget);
      expect(find.textContaining('Validó Jorge Salazar'), findsOneWidget);

      await tester.tap(find.text('Historial'));
      await tester.pumpAndSettle();
      expect(find.text('Mostrando 16 de 16 cambios'), findsOneWidget);
    });

    testWidgets('la analista puede editar pero no validar', (tester) async {
      tamano(tester, const Size(1400, 900));
      await entrarAlOrganigrama(tester, 'analista@grupoitaca.test');
      final boton = tester.widget<FilledButton>(
        find.ancestor(of: find.text('Validar organigrama'), matching: find.byType(FilledButton)),
      );
      expect(boton.onPressed, isNull);
      expect(find.text('Solo el Gerente de Unidad puede validar'), findsOneWidget);
    });

    testWidgets('en celular se ve la lista jerárquica de Andina Retail', (tester) async {
      tamano(tester, const Size(390, 844));
      await tester.pumpWidget(HubItacaApp(entorno: entornoDePrueba()));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextFormField, 'Correo'), 'gerente@andinaretail.test');
      await tester.enterText(find.widgetWithText(TextFormField, 'Contraseña'), passwordDemo);
      await tester.tap(find.text('Ingresar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Organigrama').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Tiendas'), findsWidgets);
    });
  });
}
