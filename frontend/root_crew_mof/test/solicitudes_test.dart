import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_mof/core/network/api_exception.dart';
import 'package:root_crew_mof/features/auth_tenant/data/auth_tenant_repositories_impl.dart';
import 'package:root_crew_mof/features/auth_tenant/domain/entities/rol.dart';
import 'package:root_crew_mof/features/solicitudes/data/solicitudes_repository.dart';
import 'package:root_crew_mof/features/solicitudes/domain/solicitud.dart';
import 'package:root_crew_mof/mock_backend/mock_servidor.dart';

import 'helpers/mock_helpers.dart';
import 'hub_app_test.dart' show abrirYEntrar, escritorio, menuLateral, tamano;

Matcher apiError(int codigo) =>
    throwsA(isA<ApiException>().having((e) => e.codigo, 'codigo', codigo));

void main() {
  late MockServidor servidor;

  setUp(() => servidor = servidorDePrueba());

  Future<SolicitudesRepository> repoDe(String email) async {
    final s = await AuthRepositoryImpl(servidor.cliente())
        .iniciarSesion(email: email, password: passwordDemo);
    return SolicitudesRepository(servidor.cliente(token: () => s.accessToken));
  }

  group('permisos', () {
    test('Solicitudes y Convocatorias solo para gerente y GDH', () {
      for (final m in [Modulo.solicitudes, Modulo.convocatorias]) {
        expect(Permisos.puedeVer(Rol.gerenteUnidad, m), isTrue);
        expect(Permisos.puedeVer(Rol.analistaGdh, m), isTrue);
        expect(Permisos.puedeVer(Rol.adminEmpresa, m), isFalse);
        expect(Permisos.puedeVer(Rol.superadmin, m), isFalse);
        expect(Permisos.puedeVer(Rol.postulante, m), isFalse);
      }
    });

    test('el admin no entra a la bandeja (403)', () async {
      expect((await repoDe('admin@grupoitaca.test')).listar(), apiError(403));
    });

    test('el gerente ve sus solicitudes pero no puede aprobarlas (403)', () async {
      final repo = await repoDe('gerente@grupoitaca.test');
      final todas = await repo.listar();
      expect(todas.items, isNotEmpty);
      expect(todas.items.every((s) => s.solicitanteNombre == 'Jorge Salazar'), isTrue);
      expect(todas.items.any((s) => s.estado == EstadoSolicitud.borrador), isTrue);
      expect(repo.aprobar('r-001'), apiError(403));
    });
  });

  group('bandeja GDH', () {
    test('ve solo su empresa, sin borradores, la más antigua primero', () async {
      final repo = await repoDe('analista@grupoitaca.test');
      final todas = await repo.listar();
      expect(todas.items.any((s) => s.estado == EstadoSolicitud.borrador), isFalse);
      expect(todas.items.any((s) => s.id == 'r-101'), isFalse); // es de Andina Retail
      final porRevisar = await repo.listar(estado: EstadoSolicitud.enviada);
      expect(porRevisar.items.map((s) => s.id), ['r-001', 'r-002']);
    });

    test('observar exige comentario (422) y la solicitud de otra empresa no existe (404)', () async {
      final repo = await repoDe('analista@grupoitaca.test');
      expect(repo.observar('r-001', comentario: '  '), apiError(422));
      expect(repo.aprobar('r-101'), apiError(404));
    });

    test('aprobar y observar cambian el estado, quedan en el historial y no se repiten', () async {
      final repo = await repoDe('analista@grupoitaca.test');
      final a = await repo.aprobar('r-001');
      expect(a.estado, EstadoSolicitud.aprobada);
      final o = await repo.observar('r-002', comentario: 'Indica la fecha de ingreso real.');
      expect(o.estado, EstadoSolicitud.observada);
      expect(o.comentarioGdh, 'Indica la fecha de ingreso real.');
      expect(repo.aprobar('r-001'), apiError(409));
      expect(
        servidor.auditoria.where((r) => r['entidad'] == 'requerimiento').length,
        2,
      );
    });
  });

  testWidgets('GDH: observar sin comentario no se envía; con comentario sale de la bandeja',
      (tester) async {
    tamano(tester, escritorio);
    await abrirYEntrar(tester, 'analista@grupoitaca.test');
    expect(menuLateral(tester), containsAll(['Solicitudes', 'Convocatorias']));
    await tester.tap(find.text('Solicitudes'));
    await tester.pumpAndSettle();
    expect(find.text('2 solicitudes por revisar · la más antigua primero'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Observar').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enviar observación'));
    await tester.pumpAndSettle();
    expect(find.text('El comentario es obligatorio al observar.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'Falta la fecha de ingreso.');
    await tester.tap(find.text('Enviar observación'));
    await tester.pumpAndSettle();
    expect(find.text('1 solicitud por revisar · la más antigua primero'), findsOneWidget);
    expect(find.text('Observación enviada a Jorge Salazar.'), findsOneWidget);
  });

  testWidgets('gerente: ve el estado y el comentario de GDH, sin botones de revisión', (tester) async {
    tamano(tester, escritorio);
    await abrirYEntrar(tester, 'gerente@grupoitaca.test');
    await tester.tap(find.text('Solicitudes'));
    await tester.pumpAndSettle();
    expect(find.textContaining('GDH: El MOF no tiene competencias técnicas'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Aprobar'), findsNothing);
  });
}
