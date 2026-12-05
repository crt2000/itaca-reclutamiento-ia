import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_org_chart/features/org_chart/data/org_repository.dart';
import 'package:root_crew_org_chart/features/org_chart/domain/org_models.dart';
import 'package:root_crew_org_chart/features/org_chart/presentation/org_chart_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<OrgChartController> nuevo() async {
    final c = OrgChartController(MockOrgRepository());
    await c.cargar();
    return c;
  }

  test('el mock tiene al menos 15 nodos y arranca en borrador', () async {
    final c = await nuevo();
    expect(c.nodos.length, greaterThanOrEqualTo(15));
    expect(c.estado, EstadoOrganigrama.borrador);
  });

  test('validar registra quién y cuándo; un cambio vuelve a borrador', () async {
    final c = await nuevo();
    expect(await c.validar(), isTrue);
    expect(c.estado, EstadoOrganigrama.validado);
    expect(c.validadoPor, isNotNull);
    expect(c.validadoEn, isNotNull);

    c.renombrar('p2', 'Jefe de Marketing Digital');
    expect(c.estado, EstadoOrganigrama.borrador);
    expect(c.validadoPor, isNull);
  });

  test('solo el Gerente de Unidad puede validar', () async {
    final c = await nuevo();
    c.cambiarRol(RolUsuario.analistaGdh);
    expect(await c.validar(), isFalse);
    expect(c.estado, EstadoOrganigrama.borrador);
  });

  test('mover no permite ciclos ni moverse a sí mismo', () async {
    final c = await nuevo();
    expect(c.mover('a2', 'a2'), isFalse);
    expect(c.mover('a2', 'p3'), isFalse); // p3 es descendiente de a2
    expect(c.mover('p3', 'p6'), isTrue);
    expect(c.porId('p3')!.padreId, 'p6');
  });

  test('eliminar quita el subárbol y agregar crea un nodo', () async {
    final c = await nuevo();
    final antes = c.nodos.length;
    final n = c.eliminar('a2'); // a2 + p2..p5
    expect(n, 5);
    expect(c.nodos.length, antes - 5);
    c.agregar(tipo: TipoNodo.puesto, nombre: 'Nuevo', padreId: 'a3');
    expect(c.nodos.length, antes - 4);
  });
}
