import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_mof/features/configuracion_puesto/data/configuracion_puesto_repository.dart';
import 'package:root_crew_mof/features/configuracion_puesto/data/puestos_mof_source.dart';
import 'package:root_crew_mof/features/configuracion_puesto/domain/configuracion_puesto.dart';
import 'package:root_crew_mof/features/configuracion_puesto/presentation/configuracion_puesto_page.dart';
import 'package:root_crew_mof/features/org_chart/data/api/org_api_client.dart';
import 'package:root_crew_mof/features/org_chart/domain/errors/org_exception.dart';

class _FakeOrgApi implements OrgApiClient {
  final List<String> llamadas = [];
  bool fallarPuestos = false;

  @override
  Future<dynamic> get(String ruta, {Map<String, dynamic>? query}) async {
    llamadas.add(ruta);
    if (fallarPuestos && ruta == OrgRutas.puestos) {
      throw const OrgException('Sin conexión con el servidor');
    }
    if (ruta == OrgRutas.puestos) {
      return {
        'items': [
          {
            'id': 1,
            'codigo': 'P-001',
            'nombre': 'Community Manager',
            'area_id': 10,
            'area_nombre': 'Marketing',
            'estado': 'activo',
            'tiene_mof': true,
          },
          {
            'id': 2,
            'codigo': 'P-002',
            'nombre': 'Analista de Calidad',
            'area_id': 20,
            'area_nombre': 'Operaciones',
            'estado': 'activo',
            'tiene_mof': false,
          },
        ],
        'total': 2,
        'page': 1,
        'size': 100,
        'pages': 1,
      };
    }
    if (ruta == OrgRutas.mof(1)) {
      return {
        'mision': 'Gestionar redes',
        'requisitos_deseables': [
          'Experiencia en campañas pagadas (Meta / Google Ads)',
          'Edición básica de video corto',
        ],
        'version': 2,
      };
    }
    if (ruta == OrgRutas.mof(2)) {
      throw const OrgException('MOF no encontrado', codigo: 404);
    }
    throw OrgException('Ruta no esperada: $ruta', codigo: 404);
  }

  @override
  Future<dynamic> post(String ruta, {Object? body}) => throw UnimplementedError();

  @override
  Future<dynamic> patch(String ruta, {Object? body}) => throw UnimplementedError();

  @override
  Future<dynamic> put(String ruta, {Object? body}) => throw UnimplementedError();

  @override
  Future<void> delete(String ruta) => throw UnimplementedError();
}

Future<void> _abrir(
  WidgetTester t, {
  required PuestosMofSource puestosSource,
  required ConfiguracionPuestoRepository repo,
  Size tamano = const Size(1000, 900),
}) async {
  t.view.physicalSize = tamano;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  await t.pumpWidget(
    MaterialApp(
      home: ConfiguracionPuestoPage(
        puestosSource: puestosSource,
        repositorio: repo,
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  test('PuestosMofDesdeOrgApi consulta /org/puestos y /org/puestos/{id}/mof', () async {
    final api = _FakeOrgApi();
    final source = PuestosMofDesdeOrgApi(api);

    final puestos = await source.listarPuestosActivos();
    expect(puestos, hasLength(2));
    expect(puestos.first.nombre, 'Community Manager');

    final mof1 = await source.obtenerDeseablesMof(1);
    expect(mof1.requisitosDeseables, hasLength(2));
    expect(mof1.versionMof, 2);

    final mof2 = await source.obtenerDeseablesMof(2);
    expect(mof2.requisitosDeseables, isEmpty);

    expect(api.llamadas, [
      '/api/v1/org/puestos',
      '/api/v1/org/puestos/1/mof',
      '/api/v1/org/puestos/2/mof',
    ]);
  });

  testWidgets('carga puesto, requisitos deseables del MOF y preguntas iniciales', (t) async {
    final source = PuestosMofDesdeOrgApi(_FakeOrgApi());
    final repo = ConfiguracionPuestoEnMemoria(demora: Duration.zero);

    await _abrir(t, puestosSource: source, repo: repo);

    expect(find.text('Configuración del puesto'), findsOneWidget);
    expect(find.text('Experiencia en campañas pagadas (Meta / Google Ads)'), findsOneWidget);
    expect(find.text('Edición básica de video corto'), findsOneWidget);
    expect(find.text('Total asignado: 100 pts'), findsOneWidget);
    expect(find.text('Preguntas específicas del puesto (2)'), findsOneWidget);
  });

  testWidgets('reparte 100 puntos equitativamente entre deseables', (t) async {
    final source = PuestosMofDesdeOrgApi(_FakeOrgApi());
    final repo = ConfiguracionPuestoEnMemoria(
      demora: Duration.zero,
      datosIniciales: const {},
    );

    await _abrir(t, puestosSource: source, repo: repo);
    await t.tap(find.text('Repartir 100 pts'));
    await t.pump();

    expect(find.text('50 pts'), findsNWidgets(2));
    expect(find.text('Total asignado: 100 pts'), findsOneWidget);
  });

  testWidgets('agrega una pregunta de opción múltiple, valida opciones y guarda', (t) async {
    final source = PuestosMofDesdeOrgApi(_FakeOrgApi());
    final repo = ConfiguracionPuestoEnMemoria(demora: Duration.zero);

    await _abrir(t, puestosSource: source, repo: repo);

    await t.tap(find.text('Agregar pregunta'));
    await t.pumpAndSettle();

    // Validación con texto vacío
    await t.tap(find.text('Guardar'));
    await t.pump();
    expect(find.text('Escribe el texto de la pregunta.'), findsOneWidget);

    await t.enterText(
      find.widgetWithText(TextField, 'Pregunta'),
      '¿Qué turno prefieres?',
    );
    await t.tap(find.byType(DropdownButtonFormField<TipoPreguntaPuesto>));
    await t.pumpAndSettle();
    await t.tap(find.text('Opción múltiple').last);
    await t.pumpAndSettle();

    // Validación con menos de 2 opciones
    await t.enterText(
      find.widgetWithText(TextField, 'Opciones (separadas por coma)'),
      'Mañana',
    );
    await t.tap(find.text('Guardar'));
    await t.pump();
    expect(
      find.text('Ingresa al menos 2 opciones separadas por coma.'),
      findsOneWidget,
    );

    await t.enterText(
      find.widgetWithText(TextField, 'Opciones (separadas por coma)'),
      'Mañana, Tarde',
    );
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();

    expect(find.text('¿Qué turno prefieres?'), findsOneWidget);
    expect(find.text('Preguntas específicas del puesto (3)'), findsOneWidget);

    await t.scrollUntilVisible(
      find.text('Guardar configuración'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.text('Guardar configuración'));
    await t.pumpAndSettle();

    expect(
      find.text('Configuración guardada para Community Manager.'),
      findsOneWidget,
    );

    final guardado = await repo.cargar(1);
    expect(guardado.preguntas, hasLength(3));
    expect(guardado.preguntas.last.opciones, ['Mañana', 'Tarde']);
  });

  testWidgets('elimina una pregunta y reordena la lista', (t) async {
    final source = PuestosMofDesdeOrgApi(_FakeOrgApi());
    final repo = ConfiguracionPuestoEnMemoria(demora: Duration.zero);

    await _abrir(t, puestosSource: source, repo: repo);

    await t.tap(find.byTooltip('Bajar').first);
    await t.pump();
    await t.tap(find.byTooltip('Eliminar').first);
    await t.pump();

    expect(find.text('Preguntas específicas del puesto (1)'), findsOneWidget);
  });

  testWidgets('al cambiar a un puesto sin MOF muestra aviso claro', (t) async {
    final source = PuestosMofDesdeOrgApi(_FakeOrgApi());
    final repo = ConfiguracionPuestoEnMemoria(demora: Duration.zero);

    await _abrir(t, puestosSource: source, repo: repo);

    await t.tap(find.byType(DropdownButtonFormField<int>));
    await t.pumpAndSettle();
    await t.tap(find.text('Analista de Calidad · Operaciones').last);
    await t.pumpAndSettle();

    expect(
      find.text('Este puesto aún no tiene ficha MOF registrada.'),
      findsOneWidget,
    );
    expect(
      find.text('Este puesto no tiene requisitos deseables en su ficha MOF.'),
      findsOneWidget,
    );
  });

  testWidgets('si falla la carga de puestos muestra error y botón Reintentar', (t) async {
    final api = _FakeOrgApi()..fallarPuestos = true;
    final source = PuestosMofDesdeOrgApi(api);
    final repo = ConfiguracionPuestoEnMemoria(demora: Duration.zero);

    await _abrir(t, puestosSource: source, repo: repo);

    expect(find.text('Sin conexión con el servidor'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
  });

  testWidgets('celular (390x800): se ve completo sin desbordar', (t) async {
    final source = PuestosMofDesdeOrgApi(_FakeOrgApi());
    final repo = ConfiguracionPuestoEnMemoria(demora: Duration.zero);

    await _abrir(
      t,
      puestosSource: source,
      repo: repo,
      tamano: const Size(390, 800),
    );

    expect(find.text('Configuración del puesto'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
