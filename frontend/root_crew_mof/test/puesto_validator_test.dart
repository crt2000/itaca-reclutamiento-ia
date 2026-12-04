import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_mof/features/org_chart/domain/entities/ficha_mof.dart';
import 'package:root_crew_mof/features/org_chart/domain/entities/puesto.dart';
import 'package:root_crew_mof/features/org_chart/domain/validators/puesto_validator.dart';

PuestoResumen _p(int id, int? jefe) => PuestoResumen(
      id: id,
      codigo: 'P$id',
      nombre: 'Puesto $id',
      areaId: 1,
      areaNombre: 'Área',
      estado: EstadoPuesto.activo,
      tieneMof: false,
      reportaAPuestoId: jefe,
    );

void main() {
  const valido = PuestoInput(
    nombre: 'Analista',
    areaId: 1,
    mof: FichaMof(funcionesPrincipales: ['Hacer algo']),
  );

  test('un puesto completo no tiene errores', () {
    expect(validarPuesto(valido), isEmpty);
  });

  test('marca los obligatorios', () {
    final e = validarPuesto(const PuestoInput(nombre: ' ', areaId: null));
    expect(e.keys, containsAll([CampoPuesto.nombre, CampoPuesto.area, CampoPuesto.funciones]));
  });

  test('no permite reportarse a sí mismo ni a un subordinado', () {
    final puestos = [_p(1, null), _p(2, 1), _p(3, 2)];
    final subordinados = subordinadosDe(1, puestos);
    expect(subordinados, {2, 3});

    const aSiMismo = PuestoInput(
      nombre: 'Jefe',
      areaId: 1,
      reportaAPuestoId: 1,
      mof: FichaMof(funcionesPrincipales: ['x']),
    );
    expect(validarPuesto(aSiMismo, puestoId: 1).keys, contains(CampoPuesto.reportaA));

    const aSubordinado = PuestoInput(
      nombre: 'Jefe',
      areaId: 1,
      reportaAPuestoId: 3,
      mof: FichaMof(funcionesPrincipales: ['x']),
    );
    expect(
      validarPuesto(aSubordinado, puestoId: 1, subordinados: subordinados).keys,
      contains(CampoPuesto.reportaA),
    );
  });

  test('completitud del perfil', () {
    const d = PuestoDetalle(
      id: 1,
      codigo: 'P1',
      nombre: 'X',
      areaId: 1,
      areaNombre: 'A',
      estado: EstadoPuesto.activo,
      tieneMof: true,
      mof: FichaMof(mision: 'm', funcionesPrincipales: ['f']),
    );
    expect(d.completitud, closeTo(2 / 7, 0.001));
  });
}
