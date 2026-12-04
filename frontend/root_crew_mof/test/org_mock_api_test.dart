import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_mof/features/org_chart/data/mock/org_mock_api.dart';
import 'package:root_crew_mof/features/org_chart/data/repositories/org_chart_repository_impl.dart';
import 'package:root_crew_mof/features/org_chart/domain/entities/area.dart';
import 'package:root_crew_mof/features/org_chart/domain/entities/ficha_mof.dart';
import 'package:root_crew_mof/features/org_chart/domain/entities/proceso.dart';
import 'package:root_crew_mof/features/org_chart/domain/entities/puesto.dart';
import 'package:root_crew_mof/features/org_chart/domain/errors/org_exception.dart';
import 'package:root_crew_mof/features/org_chart/domain/repositories/org_chart_repository.dart';

OrgChartRepository _repo() => OrgChartRepositoryImpl(
      OrgMockApi(
        cargarSeed: () => File(OrgMockApi.rutaSeed).readAsString(),
        latencia: Duration.zero,
      ),
    );

Matcher _errorHttp(int codigo) =>
    throwsA(isA<OrgException>().having((e) => e.codigo, 'codigo', codigo));

PuestoInput _desde(PuestoDetalle p, {int? reportaA}) => PuestoInput(
      nombre: p.nombre,
      codigo: p.codigo,
      areaId: p.areaId,
      reportaAPuestoId: reportaA,
      estado: p.estado,
      mof: p.mof ?? const FichaMof(),
    );

void main() {
  test('los datos de ejemplo traen 2 unidades de negocio, 10 puestos y 6 procesos', () async {
    final repo = _repo();
    final arbol = ArbolAreas(await repo.listarAreas());
    expect(arbol.unidades.map((a) => a.nombre), ['Conversemos', 'Marketing']);
    expect((await repo.listarTodosLosPuestos()).length, 10);
    expect((await repo.listarProcesos()).length, 6);
  });

  test('crear un puesto con ficha MOF y consultarlo de vuelta', () async {
    final repo = _repo();
    final creado = await repo.crearPuesto(
      const PuestoInput(
        nombre: 'Jefe de Selección',
        areaId: 1,
        mof: FichaMof(
          mision: 'Liderar los procesos de reclutamiento y selección.',
          funcionesPrincipales: ['Revisar requerimientos de personal', 'Conformar la terna'],
          competenciasBlandas: ['Liderazgo'],
          requisitosMinimos: ['Titulado en Psicología'],
        ),
        procesos: [VinculoProceso(procesoId: 1, rol: RolProceso.responsable)],
      ),
    );
    expect(creado.codigo, 'P0011');

    final leido = await repo.obtenerPuesto(creado.id);
    expect(leido.nombre, 'Jefe de Selección');
    expect(leido.areaNombre, 'Marketing');
    expect(leido.mof!.funcionesPrincipales, hasLength(2));
    expect(leido.mof!.version, 1);
    expect(leido.procesos.single.rol, RolProceso.responsable);
  });

  test('editar sube la versión del MOF y permite quitar el jefe', () async {
    final repo = _repo();
    final antes = await repo.obtenerPuesto(2);
    expect(antes.reportaAPuestoId, 1);
    final despues = await repo.actualizarPuesto(2, _desde(antes));
    expect(despues.reportaAPuestoId, isNull);
    expect(despues.mof!.version, 2);
  });

  test('filtrar por unidad incluye sus subáreas', () async {
    final repo = _repo();
    final mkt = await repo.listarPuestos(const FiltroPuestos(areaId: 1));
    expect(mkt.total, 4);
    final soloRaiz =
        await repo.listarPuestos(const FiltroPuestos(areaId: 1, incluirSubareas: false));
    expect(soloRaiz.total, 2);
  });

  test('la búsqueda ignora tildes y mayúsculas', () async {
    final p = await _repo().listarPuestos(const FiltroPuestos(texto: 'DISENADOR'));
    expect(p.items.map((e) => e.nombre), containsAll(['Diseñador Gráfico', 'Diseñador Web']));
  });

  test('paginación', () async {
    final p = await _repo().listarPuestos(const FiltroPuestos(tamano: 4, pagina: 3));
    expect(p.items, hasLength(2));
    expect(p.paginas, 3);
    expect(p.hayMas, isFalse);
  });

  test('un puesto no puede reportarse a sí mismo (422)', () async {
    final repo = _repo();
    final p = await repo.obtenerPuesto(1);
    expect(repo.actualizarPuesto(1, _desde(p, reportaA: 1)), _errorHttp(422));
  });

  test('no se permiten ciclos en la línea de mando (422)', () async {
    final repo = _repo();
    final jefe = await repo.obtenerPuesto(5); // Jefe de Conversemos
    // Agente de Atención (8) depende de Coordinador (6), que depende de 5.
    expect(repo.actualizarPuesto(5, _desde(jefe, reportaA: 8)), _errorHttp(422));
  });

  test('nombre vacío (422) y área inexistente (404)', () async {
    final repo = _repo();
    expect(repo.crearPuesto(const PuestoInput(nombre: '  ', areaId: 1)), _errorHttp(422));
    expect(repo.crearPuesto(const PuestoInput(nombre: 'X', areaId: 999)), _errorHttp(404));
  });

  test('no se elimina un puesto con subordinados (409), sí uno sin ellos', () async {
    final repo = _repo();
    expect(repo.eliminarPuesto(1), _errorHttp(409));
    await repo.eliminarPuesto(10);
    expect(repo.obtenerPuesto(10), _errorHttp(404));
  });
}
