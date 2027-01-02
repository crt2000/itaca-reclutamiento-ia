import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_mof/core/network/api_cliente.dart';
import 'package:root_crew_mof/core/network/api_exception.dart';
import 'package:root_crew_mof/features/org_chart/domain/entities/area.dart';
import 'package:root_crew_mof/features/org_chart/domain/entities/puesto.dart';
import 'package:root_crew_mof/features/org_chart/domain/repositories/org_chart_repository.dart';
import 'package:root_crew_mof/features/organigrama/data/organigrama_api.dart';
import 'package:root_crew_mof/features/organigrama/data/organigrama_remoto.dart';
import 'package:root_crew_org_chart/features/org_chart/data/org_repository.dart';
import 'package:root_crew_org_chart/features/org_chart/domain/org_models.dart';
import 'package:root_crew_org_chart/features/org_chart/presentation/org_chart_controller.dart';

/// Puestos y áreas fijos: Empresa > Unidad(1) > Área(2) > Puesto(10) > Puesto(11).
class _Puestos implements OrgChartRepository {
  @override
  Future<List<Area>> listarAreas() async => const [
        Area(id: 1, nombre: 'Marketing', tipo: TipoArea.unidadNegocio),
        Area(id: 2, nombre: 'Contenidos', tipo: TipoArea.area, areaPadreId: 1),
      ];

  @override
  Future<List<PuestoResumen>> listarTodosLosPuestos() async => [
        _p(10, 'Jefe de Marketing', 2, null),
        _p(11, 'Community Manager', 2, 10),
      ];

  static PuestoResumen _p(int id, String nombre, int area, int? jefe) => PuestoResumen(
        id: id,
        codigo: 'P$id',
        nombre: nombre,
        areaId: area,
        areaNombre: 'x',
        reportaAPuestoId: jefe,
        estado: EstadoPuesto.activo,
        tieneMof: false,
      );

  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');
}

class _Api implements ApiCliente {
  final llamadas = <String>[];
  var revision = 1;
  var estado = 'borrador';
  ApiException? errorAlValidar;
  var _nuevoId = 100;

  @override
  Future<dynamic> get(String ruta, {Map<String, dynamic>? query}) async {
    llamadas.add('GET $ruta ${query ?? ''}');
    return {
      'unidad_id': query!['unidad_id'],
      'estado': estado,
      'validado_por': estado == 'validado' ? 'u-1' : null,
      'validado_en': estado == 'validado' ? '2026-12-10T15:00:00Z' : null,
      'revision': revision,
    };
  }

  @override
  Future<dynamic> post(String ruta, {Object? body}) async {
    llamadas.add('POST $ruta $body');
    if (ruta == Rutas.organigramaValidar) {
      if (errorAlValidar != null) throw errorAlValidar!;
      estado = 'validado';
      return {
        'unidad_id': 1,
        'estado': 'validado',
        'validado_por': 'u-1',
        'validado_en': '2026-12-10T15:00:00Z',
        'revision': revision,
      };
    }
    return {'id': _nuevoId++};
  }

  @override
  Future<dynamic> patch(String ruta, {Object? body}) async {
    llamadas.add('PATCH $ruta $body');
    return {};
  }

  @override
  Future<void> delete(String ruta) async => llamadas.add('DELETE $ruta');

  @override
  Future<dynamic> put(String ruta, {Object? body}) => throw UnimplementedError();

  @override
  Future<dynamic> subirArchivo(String ruta,
          {required String nombreArchivo, required Uint8List bytes, String campo = 'archivo'}) =>
      throw UnimplementedError();

  @override
  Future<Uint8List> descargar(String ruta, {Map<String, dynamic>? query}) =>
      throw UnimplementedError();
}

OrganigramaRemoto _repo(_Api api, {int? unidad = 1}) => OrganigramaRemoto(
      _Puestos(),
      OrganigramaApi(api),
      nombreEmpresa: 'Grupo Ítaca',
      usuarioId: 'u-1',
      usuarioNombre: 'Carla Mendoza',
      unidadId: unidad,
    );

void main() {
  test('carga el árbol y el estado de la unidad desde la API', () async {
    final api = _Api();
    final org = await _repo(api).cargar();
    expect(org.nodos.map((n) => n.id), containsAll(['empresa', 'a1', 'a2', 'p10', 'p11']));
    expect(org.estado, EstadoOrganigrama.borrador);
    expect(api.llamadas.any((l) => l.startsWith('GET ${Rutas.organigramaEstado}')), isTrue);
  });

  test('muestra quién y cuándo validó cuando la API dice validado', () async {
    final api = _Api()..estado = 'validado';
    final org = await _repo(api).cargar();
    expect(org.estado, EstadoOrganigrama.validado);
    expect(org.validadoPor, 'Carla Mendoza');
    expect(org.validadoEn, DateTime.utc(2026, 12, 10, 15));
  });

  test('validar envía unidad y revisión consultada', () async {
    final api = _Api()..revision = 3;
    final repo = _repo(api);
    await repo.cargar();
    final r = await repo.validar('Carla Mendoza');
    expect(r.por, 'Carla Mendoza');
    expect(api.llamadas.last, contains('POST ${Rutas.organigramaValidar}'));
    expect(api.llamadas.last, contains('revision: 3'));
  });

  test('validar sin unidad asignada avisa en vez de llamar a la API', () async {
    final api = _Api();
    final repo = _repo(api, unidad: null);
    await repo.cargar();
    expect(() => repo.validar('x'), throwsA(isA<OrgRepoException>()));
    expect(api.llamadas.any((l) => l.contains('POST')), isFalse);
  });

  test('409 al validar: el controlador recarga y avisa', () async {
    final api = _Api()
      ..errorAlValidar = const ApiException('El organigrama cambió; vuelve a consultarlo.', codigo: 409);
    final c = OrgChartController(_repo(api))
      ..rol = RolUsuario.gerenteUnidad
      ..usuario = 'Carla Mendoza';
    await c.cargar();
    final cargasAntes = api.llamadas.where((l) => l.startsWith('GET')).length;
    final ok = await c.validar();
    expect(ok, isFalse);
    expect(c.estado, EstadoOrganigrama.borrador);
    expect(c.aviso, contains('recargó'));
    expect(api.llamadas.where((l) => l.startsWith('GET')).length, greaterThan(cargasAntes));
  });

  test('guarda renombrar, mover y eliminar con las rutas de áreas y puestos', () async {
    final api = _Api();
    final c = OrgChartController(_repo(api))..rol = RolUsuario.adminEmpresa;
    await c.cargar();
    c.renombrar('p11', 'CM Senior');
    c.mover('p11', 'a1');
    c.eliminar('p10');
    await c.validarColaParaPruebas();
    expect(api.llamadas, contains(startsWith('PATCH ${Rutas.puesto(11)}')));
    expect(api.llamadas.firstWhere((l) => l.startsWith('PATCH ${Rutas.puesto(11)}')),
        allOf(contains('CM Senior'), contains('area_id: 1')));
    expect(api.llamadas, contains('DELETE ${Rutas.puesto(10)}'));
  });

  test('un nodo nuevo se crea en la API y queda con su id real', () async {
    final api = _Api();
    final c = OrgChartController(_repo(api))..rol = RolUsuario.adminEmpresa;
    await c.cargar();
    c.agregar(tipo: TipoNodo.puesto, nombre: 'Diseñador', padreId: 'a2');
    await c.validarColaParaPruebas();
    expect(api.llamadas, contains(contains('POST ${Rutas.puestos}')));
    expect(api.llamadas.firstWhere((l) => l.contains('POST ${Rutas.puestos}')),
        allOf(contains('Diseñador'), contains('area_id: 2')));
  });

  test('un error de la API revierte la pantalla y se avisa', () async {
    final api = _Api();
    final c = OrgChartController(_repo(api))..rol = RolUsuario.adminEmpresa;
    await c.cargar();
    c.agregar(tipo: TipoNodo.area, nombre: 'Rara', padreId: 'p10'); // un área no cuelga de un puesto
    await c.validarColaParaPruebas();
    expect(c.aviso, contains('Un área solo puede depender'));
    expect(c.nodos.any((n) => n.nombre == 'Rara'), isFalse);
  });
}
