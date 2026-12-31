import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_mof/core/network/api_cliente.dart';
import 'package:root_crew_mof/core/network/api_exception.dart';
import 'package:root_crew_mof/features/auth_tenant/domain/entities/rol.dart';
import 'package:root_crew_mof/features/indicadores/data/indicadores_json.dart';
import 'package:root_crew_mof/features/indicadores/data/indicadores_repository_api.dart';
import 'package:root_crew_mof/features/indicadores/data/indicadores_repository_memoria.dart';
import 'package:root_crew_mof/features/indicadores/domain/indicadores.dart';
import 'package:root_crew_mof/features/indicadores/domain/indicadores_repository.dart';
import 'package:root_crew_mof/features/indicadores/presentation/indicadores_page.dart';

class _FakeApi implements ApiCliente {
  String? ultimaRuta;
  Map<String, dynamic>? ultimoQuery;
  bool fallar = false;

  @override
  Future<dynamic> get(String ruta, {Map<String, dynamic>? query}) async {
    ultimaRuta = ruta;
    ultimoQuery = query;
    if (fallar) {
      throw const ApiException('Error del servidor', codigo: 500);
    }
    return {
      'resumen': {
        'convocatorias': 1,
        'postulantes': 8,
        'con_terna': 1,
        'dias_solicitud_a_terna': 18.5,
        'dias_publicacion_a_terna': 14.5,
      },
      'convocatorias': [
        {
          'convocatoria_id': 'c-1',
          'titulo': 'Analista de Contenidos',
          'estado': 'cerrada',
          'postulantes': 8,
          'evaluados': 8,
          'cumplen_minimos': 5,
          'revisados': 6,
          'pasan': 4,
          'en_terna': 3,
          'terna_en': '2026-12-19T21:00:00Z',
          'dias_solicitud_a_terna': 18.5,
          'dias_publicacion_a_terna': 14.5,
        },
      ],
      'fuentes': [
        {
          'fuente': 'linkedin',
          'postulantes': 6,
          'evaluados': 5,
          'cumplen_minimos': 4,
          'porcentaje_cumplen': 80.0,
          'puntaje_promedio': 71.4,
          'en_terna': 2,
          'pocos_datos': false,
        },
      ],
    };
  }

  @override
  Future<dynamic> post(String ruta, {Object? body}) => throw UnimplementedError();

  @override
  Future<dynamic> patch(String ruta, {Object? body}) => throw UnimplementedError();

  @override
  Future<dynamic> put(String ruta, {Object? body}) => throw UnimplementedError();

  @override
  Future<void> delete(String ruta) => throw UnimplementedError();

  @override
  Future<dynamic> subirArchivo(
    String ruta, {
    required String nombreArchivo,
    required Uint8List bytes,
    String campo = 'archivo',
  }) =>
      throw UnimplementedError();

  @override
  Future<Uint8List> descargar(String ruta, {Map<String, dynamic>? query}) =>
      throw UnimplementedError();
}

class _RepoConFalla implements IndicadoresRepository {
  @override
  Future<TableroIndicadores> obtener({
    FiltroIndicadores filtro = const FiltroIndicadores(),
  }) =>
      throw const IndicadoresException('Sin conexión con indicadores');
}

Future<void> _abrir(
  WidgetTester t,
  IndicadoresRepository repo, {
  Size tamano = const Size(1200, 900),
  bool soloUnidad = false,
}) async {
  t.view.physicalSize = tamano;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  await t.pumpWidget(
    MaterialApp(
      home: IndicadoresPage(
        repositorio: repo,
        modoEjemplo: true,
        soloUnidad: soloUnidad,
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  group('permisos del menú', () {
    test('Admin empresa y Analista GDH ven Indicadores; otros no', () {
      expect(Permisos.puedeVer(Rol.adminEmpresa, Modulo.indicadores), isTrue);
      expect(Permisos.puedeVer(Rol.analistaGdh, Modulo.indicadores), isTrue);
      expect(Permisos.puedeVer(Rol.gerenteUnidad, Modulo.indicadores), isFalse);
      expect(Permisos.puedeVer(Rol.superadmin, Modulo.indicadores), isFalse);
      expect(Permisos.puedeVer(Rol.postulante, Modulo.indicadores), isFalse);
    });
  });

  group('capa de datos S9-5', () {
    test('IndicadoresJson mapea resumen, convocatorias y fuentes del contrato', () {
      final tablero = IndicadoresJson.tablero({
        'resumen': {
          'convocatorias': 3,
          'postulantes': 14,
          'con_terna': 1,
          'dias_solicitud_a_terna': 18.5,
          'dias_publicacion_a_terna': 14.5,
        },
        'convocatorias': [
          {
            'convocatoria_id': 'c-1',
            'titulo': 'Analista de Contenidos',
            'estado': 'cerrada',
            'postulantes': 8,
            'evaluados': 8,
            'cumplen_minimos': 5,
            'revisados': 6,
            'pasan': 4,
            'en_terna': 3,
            'terna_en': '2026-12-19T21:00:00Z',
            'dias_solicitud_a_terna': 18.5,
            'dias_publicacion_a_terna': 14.5,
          },
        ],
        'fuentes': [
          {
            'fuente': 'linkedin',
            'postulantes': 6,
            'evaluados': 5,
            'cumplen_minimos': 4,
            'porcentaje_cumplen': 80.0,
            'puntaje_promedio': 71.4,
            'en_terna': 2,
            'pocos_datos': false,
          },
        ],
      });

      expect(tablero.resumen.convocatorias, 3);
      expect(tablero.resumen.postulantes, 14);
      expect(tablero.resumen.diasPublicacionATerna, 14.5);
      expect(tablero.convocatorias.single.enTerna, 3);
      expect(tablero.fuentes.single.etiquetaFuente, 'LinkedIn');
    });

    test('IndicadoresRepositoryMemoria filtra por convocatoria y recalcula resumen', () async {
      final repo = IndicadoresRepositoryMemoria(demora: Duration.zero);

      final todo = await repo.obtener();
      expect(todo.resumen.convocatorias, 3);
      expect(todo.resumen.postulantes, 14);
      expect(todo.fuentes, hasLength(4));

      final filtrado = await repo.obtener(
        filtro: const FiltroIndicadores(
          convocatoriaId: '00000000-0000-0000-0000-000000000001',
        ),
      );
      expect(filtrado.resumen.convocatorias, 1);
      expect(filtrado.resumen.postulantes, 8);
      expect(filtrado.resumen.conTerna, 1);
      expect(filtrado.convocatorias.single.titulo, 'Analista de Contenidos');
      expect(filtrado.fuentes, hasLength(2));
    });

    test('IndicadoresRepositoryApi consulta /api/v1/indicadores con filtros', () async {
      final api = _FakeApi();
      final repo = IndicadoresRepositoryApi(api);

      final tablero = await repo.obtener(
        filtro: FiltroIndicadores(
          convocatoriaId: 'c-1',
          desde: DateTime(2026, 12, 1),
        ),
      );

      expect(api.ultimaRuta, Rutas.indicadores);
      expect(api.ultimoQuery, {
        'convocatoria_id': 'c-1',
        'desde': '2026-12-01',
      });
      expect(tablero.resumen.postulantes, 8);

      api.fallar = true;
      expect(
        () => repo.obtener(),
        throwsA(isA<IndicadoresException>()),
      );
    });
  });

  group('IndicadoresPage', () {
    testWidgets('muestra resumen, gráficos por convocatoria y por fuente', (t) async {
      final repo = IndicadoresRepositoryMemoria(demora: Duration.zero);
      await _abrir(t, repo);

      expect(find.text('Indicadores del proceso'), findsOneWidget);
      expect(find.text('14.5 d'), findsOneWidget);
      expect(find.text('Postulantes por convocatoria'), findsOneWidget);
      expect(find.text('Analista de Contenidos'), findsOneWidget);

      await t.scrollUntilVisible(
        find.text('Candidatos por fuente'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Candidatos por fuente'), findsOneWidget);
      expect(find.text('LinkedIn'), findsOneWidget);
      expect(find.text('Facebook'), findsOneWidget);

      await t.scrollUntilVisible(
        find.text('Pocos datos').first,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Pocos datos'), findsNWidgets(2));
    });

    testWidgets('filtra por convocatoria desde el selector', (t) async {
      final repo = IndicadoresRepositoryMemoria(demora: Duration.zero);
      await _abrir(t, repo);

      await t.tap(find.byType(DropdownButtonFormField<String?>));
      await t.pumpAndSettle();
      await t.tap(find.text('Asesor de Atención al Cliente').last);
      await t.pumpAndSettle();

      expect(find.text('Analista de Contenidos'), findsNothing);
      expect(find.text('Sin terna'), findsOneWidget);
    });

    testWidgets('muestra aviso de unidad para gerente', (t) async {
      final repo = IndicadoresRepositoryMemoria(demora: Duration.zero);
      await _abrir(t, repo, soloUnidad: true);

      expect(
        find.text('Mostrando indicadores de las convocatorias de tu unidad.'),
        findsOneWidget,
      );
    });

    testWidgets('muestra error y botón Reintentar si falla', (t) async {
      await _abrir(t, _RepoConFalla());

      expect(find.text('Sin conexión con indicadores'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets('celular (360x800): se ve completo sin desbordar', (t) async {
      final repo = IndicadoresRepositoryMemoria(demora: Duration.zero);
      await _abrir(t, repo, tamano: const Size(360, 800));

      expect(find.text('Indicadores del proceso'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });
}
