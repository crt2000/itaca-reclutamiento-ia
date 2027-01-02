import 'package:flutter_test/flutter_test.dart';
import 'package:root_crew_mof/core/network/api_exception.dart';
import 'package:root_crew_mof/features/auth_tenant/data/auth_tenant_repositories_impl.dart';
import 'package:root_crew_mof/features/auth_tenant/domain/entities/empresa.dart';
import 'package:root_crew_mof/features/auth_tenant/domain/entities/rol.dart';
import 'package:root_crew_mof/features/auth_tenant/domain/entities/sesion.dart';
import 'package:root_crew_mof/features/auth_tenant/domain/repositories/auth_tenant_repositories.dart';
import 'package:root_crew_mof/features/auth_tenant/domain/validators/validadores.dart';
import 'package:root_crew_mof/mock_backend/mock_servidor.dart';

import 'helpers/mock_helpers.dart';

Matcher apiError(int codigo) =>
    throwsA(isA<ApiException>().having((e) => e.codigo, 'codigo', codigo));

void main() {
  late MockServidor servidor;
  late AuthRepository auth;

  setUp(() {
    servidor = servidorDePrueba();
    auth = AuthRepositoryImpl(servidor.cliente());
  });

  Future<Sesion> entrar(String email) => auth.iniciarSesion(email: email, password: passwordDemo);

  UsuariosRepository usuariosDe(Sesion s) =>
      UsuariosRepositoryImpl(servidor.cliente(token: () => s.accessToken));

  EmpresasRepository empresasDe(Sesion s) =>
      EmpresasRepositoryImpl(servidor.cliente(token: () => s.accessToken));

  group('login', () {
    test('devuelve usuario, rol, empresa y tokens', () async {
      final s = await entrar('Admin@GrupoItaca.test '); // mayúsculas y espacio
      expect(s.usuario.nombre, 'Carla Mendoza');
      expect(s.usuario.rol, Rol.adminEmpresa);
      expect(s.tenantId, empresaA);
      expect(s.tenantNombre, 'Grupo Ítaca');
      expect(s.accessToken, isNotEmpty);
      expect(s.refreshToken, isNotEmpty);
    });

    test('contraseña incorrecta y correo inexistente dan el mismo 401', () async {
      final e1 = await auth
          .iniciarSesion(email: 'admin@grupoitaca.test', password: 'mala')
          .then<Object?>((_) => null, onError: (Object e) => e);
      final e2 = await auth
          .iniciarSesion(email: 'nadie@grupoitaca.test', password: passwordDemo)
          .then<Object?>((_) => null, onError: (Object e) => e);
      expect((e1 as ApiException).codigo, 401);
      expect((e2 as ApiException).codigo, 401);
      expect(e1.mensaje, e2.mensaje); // no revela qué correos existen
    });

    test('usuario desactivado: 403', () async {
      expect(entrar('rosa.quispe@grupoitaca.test'), apiError(403));
    });
  });

  group('aislamiento entre empresas', () {
    test('cada admin ve solo los usuarios de su empresa', () async {
      final a = await usuariosDe(await entrar('admin@grupoitaca.test')).listar();
      final b = await usuariosDe(await entrar('admin@andinaretail.test')).listar();
      expect(a.map((u) => u.tenantId).toSet(), {empresaA});
      expect(b.map((u) => u.tenantId).toSet(), {empresaB});
      expect(a.any((u) => u.email == 'admin@andinaretail.test'), isFalse);
    });

    test('la empresa A no puede modificar un usuario de B (404)', () async {
      final repoA = usuariosDe(await entrar('admin@grupoitaca.test'));
      expect(repoA.cambiarEstado('u-b-02', activo: false), apiError(404));
      expect(repoA.cambiarRol('u-b-02', Rol.postulante), apiError(404));
      // Y el usuario de B sigue intacto.
      final b = await usuariosDe(await entrar('admin@andinaretail.test')).listar();
      expect(b.firstWhere((u) => u.id == 'u-b-02').activo, isTrue);
    });

    test('sin token o con token inválido: 401', () async {
      final sinToken = UsuariosRepositoryImpl(servidor.cliente());
      final falso = UsuariosRepositoryImpl(servidor.cliente(token: () => 'mock.inventado'));
      expect(sinToken.listar(), apiError(401));
      expect(falso.listar(), apiError(401));
    });
  });

  group('permisos por rol', () {
    test('matriz del menú', () {
      expect(Permisos.puedeVer(Rol.superadmin, Modulo.empresas), isTrue);
      expect(Permisos.puedeVer(Rol.superadmin, Modulo.puestos), isFalse);
      expect(Permisos.puedeVer(Rol.adminEmpresa, Modulo.usuarios), isTrue);
      expect(Permisos.puedeVer(Rol.gerenteUnidad, Modulo.importacion), isFalse);
      expect(Permisos.puedeVer(Rol.analistaGdh, Modulo.auditoria), isFalse);
      expect(Permisos.puedeVer(Rol.postulante, Modulo.puestos), isFalse);
      expect(Permisos.rolesAsignables(Rol.adminEmpresa), isNot(contains(Rol.superadmin)));
      for (final rol in Rol.values) {
        expect(Permisos.matriz[rol], isNotEmpty, reason: '$rol debe ver al menos una sección');
      }
    });

    test('el backend simulado rechaza lo que el rol no puede hacer (403)', () async {
      final gerente = await entrar('gerente@grupoitaca.test');
      final admin = await entrar('admin@grupoitaca.test');
      expect(usuariosDe(gerente).listar(), apiError(403));
      expect(empresasDe(admin).listar(), apiError(403));
    });

    test('un admin no puede crear un Superadmin', () async {
      final repo = usuariosDe(await entrar('admin@grupoitaca.test'));
      expect(
        repo.crear(const NuevoUsuario(nombre: 'Intruso', email: 'x@grupoitaca.test', rol: Rol.superadmin)),
        apiError(403),
      );
    });
  });

  group('gestión de usuarios', () {
    test('crear usuario y respetar el máximo de la licencia', () async {
      // Andina Retail: licencia de 5 usuarios y 3 activos.
      final repo = usuariosDe(await entrar('admin@andinaretail.test'));
      await repo.crear(const NuevoUsuario(nombre: 'Ana Ríos', email: 'ana@andinaretail.test', rol: Rol.analistaGdh));
      await repo.crear(const NuevoUsuario(nombre: 'Luis Soto', email: 'luis@andinaretail.test', rol: Rol.postulante));
      expect(
        repo.crear(const NuevoUsuario(nombre: 'Uno Más', email: 'mas@andinaretail.test', rol: Rol.postulante)),
        apiError(409),
      );
    });

    test('correo duplicado: 409', () async {
      final repo = usuariosDe(await entrar('admin@grupoitaca.test'));
      expect(
        repo.crear(const NuevoUsuario(nombre: 'Copia', email: 'GERENTE@grupoitaca.test', rol: Rol.postulante)),
        apiError(409),
      );
    });

    test('no puede desactivarse ni cambiarse el rol a sí mismo', () async {
      final s = await entrar('admin@grupoitaca.test');
      final repo = usuariosDe(s);
      expect(repo.cambiarEstado(s.usuario.id, activo: false), apiError(422));
      expect(repo.cambiarRol(s.usuario.id, Rol.postulante), apiError(422));
    });

    test('desactivar a alguien cierra su sesión y le impide entrar', () async {
      final gerente = await entrar('gerente@grupoitaca.test');
      final repo = usuariosDe(await entrar('admin@grupoitaca.test'));
      final u = await repo.cambiarEstado(gerente.usuario.id, activo: false);
      expect(u.activo, isFalse);
      expect(auth.renovar(gerente), apiError(401));
      expect(entrar('gerente@grupoitaca.test'), apiError(403));
    });

    test('cambiar rol', () async {
      final repo = usuariosDe(await entrar('admin@grupoitaca.test'));
      final u = await repo.cambiarRol('u-a-04', Rol.analistaGdh);
      expect(u.rol, Rol.analistaGdh);
    });
 
    test('gerente: unidad opcional al invitar, se asigna después y se pierde al cambiar de rol', () async {
      final repo = usuariosDe(await entrar('admin@grupoitaca.test'));
      final g = await repo.crear(
        const NuevoUsuario(nombre: 'Gina Paz', email: 'gina@grupoitaca.test', rol: Rol.gerenteUnidad),
      );
      expect(g.unidadId, isNull);
      expect((await repo.asignarUnidad(g.id, 7)).unidadId, 7);
      expect((await repo.cambiarRol(g.id, Rol.analistaGdh)).unidadId, isNull);
    });

    test('solo el gerente puede tener unidad (422)', () async {
      final repo = usuariosDe(await entrar('admin@grupoitaca.test'));
      final a = await repo.crear(
        const NuevoUsuario(nombre: 'Ana Ríos', email: 'ana@grupoitaca.test', rol: Rol.analistaGdh),
      );
      expect(repo.asignarUnidad(a.id, 7), apiError(422));
    });
  });

  group('activar cuenta', () {
    test('el invitado no entra hasta activar; el código es de un solo uso', () async {
      final repo = usuariosDe(await entrar('admin@grupoitaca.test'));
      final nuevo = await repo.crear(
        const NuevoUsuario(nombre: 'Rita Vega', email: 'rita@grupoitaca.test', rol: Rol.analistaGdh),
      );
      expect(entrar('rita@grupoitaca.test'), apiError(403));

      final codigo = servidor.codigoDe(nuevo.id)!;
      await auth.activarCuenta(codigo: codigo, password: 'mi frase muy segura');
      final s = await auth.iniciarSesion(email: 'rita@grupoitaca.test', password: 'mi frase muy segura');
      expect(s.usuario.nombre, 'Rita Vega');

      expect(auth.activarCuenta(codigo: codigo, password: 'otra frase segura'), apiError(401));
    });

    test('contraseña corta 422 y código inventado 401', () async {
      final repo = usuariosDe(await entrar('admin@grupoitaca.test'));
      final nuevo = await repo.crear(
        const NuevoUsuario(nombre: 'Rita Vega', email: 'rita@grupoitaca.test', rol: Rol.analistaGdh),
      );
      expect(auth.activarCuenta(codigo: servidor.codigoDe(nuevo.id)!, password: 'corta'), apiError(422));
      expect(auth.activarCuenta(codigo: 'x' * 30, password: 'mi frase muy segura'), apiError(401));
    });
  });

  group('panel Superadmin', () {
    test('lista empresas cliente (sin la de la plataforma)', () async {
      final empresas = await empresasDe(await entrar('superadmin@itaca.test')).listar();
      expect(empresas.map((e) => e.nombre), ['Andina Retail', 'Constructora Sur', 'Grupo Ítaca']);
      final andina = empresas.first;
      expect(andina.administrador?.email, 'admin@andinaretail.test');
      expect(andina.usuariosActivos, 3);
      expect(andina.estadoLicencia(DateTime(2026, 12, 4)), EstadoLicencia.porVencer);
    });

    test('crear empresa, asignar administrador y registrar licencia', () async {
      final repo = empresasDe(await entrar('superadmin@itaca.test'));
      final e = await repo.crear(const NuevaEmpresa(nombre: 'Clínica Norte', ruc: '20111222333'));
      expect(e.administrador, isNull);
      expect(e.licencia, isNull);

      final conAdmin = await repo.asignarAdministrador(
        e.id,
        const NuevoAdministrador(nombre: 'Elena Prado', email: 'elena@clinicanorte.test'),
      );
      expect(conAdmin.administrador?.nombre, 'Elena Prado');

      final conLicencia = await repo.registrarLicencia(
        e.id,
        DatosLicencia(
          plan: PlanLicencia.empresarial,
          maxUsuarios: 50,
          inicio: DateTime(2026, 12, 1),
          fin: DateTime(2027, 11, 30),
        ),
      );
      expect(conLicencia.licencia?.plan, PlanLicencia.empresarial);
      expect(conLicencia.licencia?.maxUsuarios, 50);

      // El nuevo administrador ya puede entrar.
      final s = await entrar('elena@clinicanorte.test');
      expect(s.usuario.rol, Rol.adminEmpresa);
      expect(s.tenantId, e.id);
    });

    test('RUC repetido 409, RUC inválido 422, fechas al revés 422', () async {
      final repo = empresasDe(await entrar('superadmin@itaca.test'));
      expect(repo.crear(const NuevaEmpresa(nombre: 'Copia', ruc: '20601234567')), apiError(409));
      expect(repo.crear(const NuevaEmpresa(nombre: 'Mal RUC', ruc: '123')), apiError(422));
      expect(
        repo.registrarLicencia(
          '33333333-3333-3333-3333-333333333333',
          DatosLicencia(
            plan: PlanLicencia.basico,
            maxUsuarios: 5,
            inicio: DateTime(2027, 1, 1),
            fin: DateTime(2026, 1, 1),
          ),
        ),
        apiError(422),
      );
    });
  });

  group('tokens', () {
    test('renovar entrega un token nuevo y el anterior deja de servir', () async {
      final s = await entrar('admin@grupoitaca.test');
      final nueva = await auth.renovar(s);
      expect(nueva.accessToken, isNot(s.accessToken));
      expect(usuariosDe(s).listar(), apiError(401));
      expect(await usuariosDe(nueva).listar(), isNotEmpty);
      // El refresh token anterior ya no se puede reutilizar (rotación).
      expect(auth.renovar(s), apiError(401));
    });

    test('al pasar la vida máxima de la sesión, renovar da 401', () async {
      var ahora = DateTime(2026, 12, 4, 10);
      servidor = servidorDePrueba(
        duracionToken: const Duration(minutes: 1),
        duracionSesion: const Duration(minutes: 5),
        reloj: () => ahora,
      );
      auth = AuthRepositoryImpl(servidor.cliente());
      final s = await entrar('admin@grupoitaca.test');
      ahora = ahora.add(const Duration(minutes: 2));
      expect(usuariosDe(s).listar(), apiError(401)); // access token vencido
      final s2 = await auth.renovar(s); // pero la sesión sigue viva
      ahora = ahora.add(const Duration(minutes: 4));
      expect(auth.renovar(s2), apiError(401));
    });

    test('cerrar sesión invalida los tokens', () async {
      final s = await entrar('admin@grupoitaca.test');
      await auth.cerrarSesion(s);
      expect(usuariosDe(s).listar(), apiError(401));
      expect(auth.renovar(s), apiError(401));
    });
  });

  group('validadores', () {
    test('correo', () {
      expect(Validadores.email('ana@empresa.pe'), isNull);
      expect(Validadores.email(''), isNotNull);
      expect(Validadores.email('ana@empresa'), isNotNull);
      expect(Validadores.email('ana empresa.pe'), isNotNull);
    });

    test('RUC', () {
      expect(Validadores.ruc('20601234567'), isNull);
      expect(Validadores.ruc('10456789012'), isNull);
      expect(Validadores.ruc('30601234567'), isNotNull);
      expect(Validadores.ruc('2060123456'), isNotNull);
    });
  });
}
