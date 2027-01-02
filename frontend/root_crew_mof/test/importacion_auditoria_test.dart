import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_mof/core/network/api_exception.dart';
import 'package:root_crew_mof/features/audit/data/auditoria_repository.dart';
import 'package:root_crew_mof/features/audit/domain/registro_auditoria.dart';
import 'package:root_crew_mof/features/auth_tenant/data/auth_tenant_repositories_impl.dart';
import 'package:root_crew_mof/features/auth_tenant/domain/entities/sesion.dart';
import 'package:root_crew_mof/features/org_chart/domain/entities/ficha_mof.dart';
import 'package:root_crew_mof/features/org_chart/domain/entities/proceso.dart';
import 'package:root_crew_mof/features/org_chart/domain/entities/puesto.dart';
import 'package:root_crew_mof/features/org_import_export/data/import_export_repository.dart';
import 'package:root_crew_mof/features/org_import_export/domain/lote_importacion.dart';
import 'package:root_crew_mof/mock_backend/mock_servidor.dart';

import 'helpers/mock_helpers.dart';

Matcher apiError(int codigo) =>
    throwsA(isA<ApiException>().having((e) => e.codigo, 'codigo', codigo));

final _bytes = Uint8List.fromList([1, 2, 3]);

void main() {
  late MockServidor servidor;

  setUp(() => servidor = servidorDePrueba());

  Future<Sesion> entrar(String email) =>
      AuthRepositoryImpl(servidor.cliente()).iniciarSesion(email: email, password: passwordDemo);

  ImportExportRepository importacionDe(Sesion s) =>
      ImportExportRepository(servidor.cliente(token: () => s.accessToken));

  AuditoriaRepository auditoriaDe(Sesion s) =>
      AuditoriaRepository(servidor.cliente(token: () => s.accessToken));

  group('importación (respuestas reales del backend de Dandy)', () {
    test('archivo con errores: vista previa con 9 errores y no se puede confirmar', () async {
      final repo = importacionDe(await entrar('analista@grupoitaca.test'));
      final lote = await repo.vistaPrevia(nombre: 'S5_Dandy_Prueba_con_errores.xlsx', bytes: _bytes);
      expect(lote.estado, EstadoLote.vistaPrevia);
      expect(lote.errores, hasLength(9));
      expect(lote.resumen.totalFilas, 34);
      expect(lote.resumen.filasConErrores, 9);
      expect(lote.sePuedeConfirmar, isFalse);
      expect(lote.erroresPorFila[12]!.single.columna, 'reporta_a');

      await expectLater(
        repo.confirmar(lote.id),
        throwsA(isA<ApiException>()
            .having((e) => e.codigo, 'codigo', 422)
            .having((e) => e.detalles, 'detalles', hasLength(9))
            .having((e) => e.mensaje, 'mensaje', contains('No se guardó nada'))),
      );
    });

    test('archivo válido: confirmar una sola vez y queda en el historial', () async {
      final s = await entrar('admin@grupoitaca.test');
      final repo = importacionDe(s);
      final lote = await repo.vistaPrevia(nombre: 'organigrama.csv', bytes: _bytes);
      expect(lote.tieneErrores, isFalse);
      expect(lote.formato, 'csv');

      final confirmado = await repo.confirmar(lote.id);
      expect(confirmado.estado, EstadoLote.confirmado);
      expect(confirmado.confirmadoEn, isNotNull);
      expect(repo.confirmar(lote.id), apiError(409));

      final historial = await auditoriaDe(s).listar(
        const FiltroAuditoria(accion: AccionAuditoria.importar),
      );
      expect(historial.items.single.usuarioNombre, 'Carla Mendoza');
      expect(historial.items.single.entidadNombre, 'organigrama.csv');
    });

    test('formato no soportado y archivo vacío: 422', () async {
      final repo = importacionDe(await entrar('analista@grupoitaca.test'));
      expect(repo.vistaPrevia(nombre: 'notas.txt', bytes: _bytes), apiError(422));
      expect(repo.vistaPrevia(nombre: 'vacio.xlsx', bytes: Uint8List(0)), apiError(422));
    });

    test('un lote de la empresa A no existe para la empresa B', () async {
      final a = importacionDe(await entrar('analista@grupoitaca.test'));
      final lote = await a.vistaPrevia(nombre: 'ok.xlsx', bytes: _bytes);
      final b = importacionDe(await entrar('analista@andinaretail.test'));
      expect(b.confirmar(lote.id), apiError(404));
    });

    test('plantilla y exportación devuelven el archivo', () async {
      final repo = importacionDe(await entrar('analista@grupoitaca.test'));
      final xlsx = await repo.descargarPlantilla('xlsx');
      expect(xlsx.sublist(0, 2), [0x50, 0x4B]); // un .xlsx es un ZIP ("PK")
      final csv = await repo.exportar('csv');
      expect(String.fromCharCodes(csv), contains('codigo_puesto'));
    });

    test('el gerente no puede importar (403)', () async {
      final repo = importacionDe(await entrar('gerente@grupoitaca.test'));
      expect(repo.vistaPrevia(nombre: 'ok.xlsx', bytes: _bytes), apiError(403));
    });
  });

  group('auditoría', () {
    test('ordenada del más reciente al más antiguo y solo de su empresa', () async {
      final a = await auditoriaDe(await entrar('gerente@grupoitaca.test')).listar(const FiltroAuditoria());
      expect(a.total, 15);
      expect(a.items.first.fecha.isAfter(a.items.last.fecha), isTrue);

      final b = await auditoriaDe(await entrar('gerente@andinaretail.test')).listar(const FiltroAuditoria());
      expect(b.total, 3);
      expect(b.items.any((r) => r.entidadNombre == 'Jefe de Marketing'), isFalse);
    });

    test('filtros por usuario, entidad, acción y fechas', () async {
      final repo = auditoriaDe(await entrar('admin@grupoitaca.test'));
      final porUsuario = await repo.listar(const FiltroAuditoria(usuario: 'jorge'));
      expect(porUsuario.items.map((r) => r.usuarioNombre).toSet(), {'Jorge Salazar'});

      final areas = await repo.listar(const FiltroAuditoria(entidad: EntidadAuditoria.area));
      expect(areas.items.every((r) => r.entidad == EntidadAuditoria.area), isTrue);
      expect(areas.total, 3);

      final validaciones = await repo.listar(const FiltroAuditoria(accion: AccionAuditoria.validar));
      expect(validaciones.items.single.valorNuevo, 'validado');

      final dia = await repo.listar(
        FiltroAuditoria(desde: DateTime(2026, 12, 4), hasta: DateTime(2026, 12, 4)),
      );
      expect(dia.items.every((r) => r.fecha.toLocal().day == 4), isTrue);
      expect(dia.total, greaterThan(0));
    });

    test('paginación', () async {
      final repo = auditoriaDe(await entrar('admin@grupoitaca.test'));
      final p1 = await repo.listar(const FiltroAuditoria(), tamano: 10);
      final p2 = await repo.listar(const FiltroAuditoria(), pagina: 2, tamano: 10);
      expect(p1.items, hasLength(10));
      expect(p2.items, hasLength(5));
      expect(p1.paginas, 2);
    });

    test('el analista no ve el historial (403)', () async {
      final repo = auditoriaDe(await entrar('analista@grupoitaca.test'));
      expect(repo.listar(const FiltroAuditoria()), apiError(403));
    });

    test('editar un puesto en la pantalla de Dayana queda registrado con mi usuario', () async {
      final entorno = entornoDePrueba(servidor: servidor);
      final s = await entrar('analista@grupoitaca.test');
      final servicios = entorno.serviciosPara(s, token: () => s.accessToken, alNoAutorizado: () {});
      final org = servicios.orgChart;

      final antes = await org.obtenerPuesto(3); // Community Manager
      await org.actualizarPuesto(
        3,
        PuestoInput(
          nombre: 'Community Manager Senior',
          areaId: antes.areaId,
          codigo: antes.codigo,
          reportaAPuestoId: antes.reportaAPuestoId,
          estado: antes.estado,
          mof: antes.mof ?? const FichaMof(),
          procesos: [
            for (final p in antes.procesos) VinculoProceso(procesoId: p.procesoId, rol: p.rol),
          ],
        ),
      );

      final admin = await entrar('admin@grupoitaca.test');
      final h = await auditoriaDe(admin).listar(const FiltroAuditoria(usuario: 'Lucía'));
      final r = h.items.first;
      expect(r.accion, AccionAuditoria.editar);
      expect(r.campo, 'nombre');
      expect(r.valorAnterior, 'Community Manager');
      expect(r.valorNuevo, 'Community Manager Senior');
      expect(r.usuarioNombre, 'Lucía Paredes');
    });
  });
}
