import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_mof/core/network/api_exception.dart';
import 'package:root_crew_mof/features/auth_tenant/domain/entities/rol.dart';
import 'package:root_crew_mof/features/auth_tenant/domain/entities/sesion.dart';
import 'package:root_crew_mof/features/auth_tenant/domain/entities/usuario.dart';
import 'package:root_crew_mof/features/auth_tenant/domain/repositories/auth_tenant_repositories.dart';
import 'package:root_crew_mof/features/auth_tenant/presentation/sesion_controller.dart';

/// Auth falso: cada token dura [vida]; renovar falla si [rechazarRenovacion].
class _AuthFalso implements AuthRepository {
  _AuthFalso(this.ahora);

  DateTime Function() ahora;
  Duration vida = const Duration(minutes: 10);
  bool rechazarRenovacion = false;
  int renovaciones = 0;
  int cierres = 0;

  Sesion _sesion(int n) => Sesion(
        usuario: const Usuario(
          id: 'u1',
          nombre: 'Ana',
          email: 'ana@x.test',
          rol: Rol.analistaGdh,
          tenantId: 't1',
        ),
        tenantNombre: 'Empresa',
        accessToken: 'token-$n',
        refreshToken: 'refresh-$n',
        expiraEn: ahora().add(vida),
      );

  @override
  Future<Sesion> iniciarSesion({required String email, required String password}) async {
    if (password != 'ok') throw const ApiException('Correo o contraseña incorrectos.', codigo: 401);
    return _sesion(0);
  }

  @override
  Future<Sesion> renovar(Sesion sesion) async {
    if (rechazarRenovacion) throw const ApiException('vencida', codigo: 401);
    return _sesion(++renovaciones);
  }

  @override
  Future<void> cerrarSesion(Sesion sesion) async => cierres++;

  @override
  Future<void> activarCuenta({required String codigo, required String password}) async {
    if (codigo != 'codigo-valido') throw const ApiException('Invitación inválida o vencida.', codigo: 401);
  }
}

void main() {
  testWidgets('renueva el token antes de que venza, sin avisar a la pantalla', (tester) async {
    var t = DateTime(2026, 12, 4, 10);
    final auth = _AuthFalso(() => t);
    final c = SesionController(auth, reloj: () => t);
    var avisos = 0;
    c.addListener(() => avisos++);

    await c.iniciarSesion(email: 'ana@x.test', password: 'ok');
    expect(c.token, 'token-0');
    expect(avisos, 1);

    // 80 % de 10 min = 8 min.
    t = t.add(const Duration(minutes: 8));
    await tester.pump(const Duration(minutes: 8));
    expect(auth.renovaciones, 1);
    expect(c.token, 'token-1');
    expect(avisos, 1);
    c.dispose();
  });

  testWidgets('si la renovación es rechazada, la sesión vence con aviso', (tester) async {
    var t = DateTime(2026, 12, 4, 10);
    final auth = _AuthFalso(() => t);
    final c = SesionController(auth, reloj: () => t);
    await c.iniciarSesion(email: 'ana@x.test', password: 'ok');

    auth.rechazarRenovacion = true;
    t = t.add(const Duration(minutes: 8));
    await tester.pump(const Duration(minutes: 8));
    expect(c.iniciada, isFalse);
    expect(c.aviso, 'Tu sesión venció. Vuelve a iniciar sesión.');
    c.dispose();
  });

  testWidgets('un 401 en cualquier pantalla cierra la sesión; cerrar a mano no deja aviso',
      (tester) async {
    final auth = _AuthFalso(DateTime.now);
    final c = SesionController(auth);
    await c.iniciarSesion(email: 'ana@x.test', password: 'ok');
    c.sesionVencida();
    expect(c.iniciada, isFalse);
    expect(c.aviso, isNotNull);

    await c.iniciarSesion(email: 'ana@x.test', password: 'ok');
    expect(c.aviso, isNull);
    await c.cerrarSesion();
    expect(c.iniciada, isFalse);
    expect(c.aviso, isNull);
    expect(auth.cierres, 1);
    c.dispose();
  });

  test('login fallido no inicia sesión', () async {
    final c = SesionController(_AuthFalso(DateTime.now));
    await expectLater(
      c.iniciarSesion(email: 'ana@x.test', password: 'mala'),
      throwsA(isA<ApiException>()),
    );
    expect(c.iniciada, isFalse);
    c.dispose();
  });

  test('activar cuenta deja un aviso de éxito y no inicia sesión', () async {
    final c = SesionController(_AuthFalso(DateTime.now));
    await c.activarCuenta(codigo: 'codigo-valido', password: 'una frase segura');
    expect(c.iniciada, isFalse);
    expect(c.avisoEsExito, isTrue);
    expect(c.aviso, contains('activada'));
    expect(
      c.activarCuenta(codigo: 'otro', password: 'una frase segura'),
      throwsA(isA<ApiException>()),
    );
  });
}
