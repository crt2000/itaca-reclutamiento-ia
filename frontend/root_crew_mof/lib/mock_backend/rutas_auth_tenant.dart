import '../core/network/api_exception.dart';
import '../features/auth_tenant/domain/entities/rol.dart';
import '../features/auth_tenant/domain/validators/validadores.dart';
import 'mock_servidor.dart';

/// auth/login, auth/refresh, auth/logout, auth/activar, tenants y usuarios.
/// Contrato: docs/auth_tenant/CONTRATO_API_FRONT.md
class RutasAuthTenant {
  RutasAuthTenant._();

  // ------------------------------------------------------------ Públicas

  static MockRespuesta? publica(MockServidor s, MockPeticion p, List<String> seg) {
    if (p.metodo != 'POST') return null;
    final b = p.cuerpo;
    switch (seg) {
      case ['auth', 'login']:
        return MockRespuesta(_login(s, b));
      case ['auth', 'refresh']:
        return MockRespuesta(s.renovarSesion(b['refresh_token'] as String?));
      case ['auth', 'logout']:
        s.cerrarSesion(b['refresh_token'] as String?);
        return const MockRespuesta(null);
      case ['auth', 'activar']:
        _activar(s, b);
        return const MockRespuesta(null);
    }
    return null;
  }

  /// Igual que el backend: el código es de un solo uso y vence en 24 h.
  /// Código inválido, usado o vencido → 401 con un único mensaje.
  static void _activar(MockServidor s, Map<String, dynamic> b) {
    final codigo = '${b['token'] ?? ''}'.trim();
    final password = '${b['password'] ?? ''}';
    if (codigo.length < 20 || codigo.length > 256) {
      throw invalido('Código inválido.', campo: 'token');
    }
    final ePassword = Validadores.passwordNueva(password);
    if (ePassword != null) throw invalido(ePassword, campo: 'password');
    final invitacion = s.invitaciones.remove(codigo);
    final vence = invitacion?['vence'] as DateTime?;
    final usuario = s.usuarioPorId(invitacion?['usuario_id'] as String?);
    if (usuario == null || vence == null || !s.reloj().isBefore(vence)) {
      throw const ApiException('Invitación inválida o vencida.', codigo: 401);
    }
    usuario['password'] = password;
    usuario['activo'] = true;
    usuario.remove('pendiente');
  }

  static Map<String, dynamic> _login(MockServidor s, Map<String, dynamic> b) {
    final email = '${b['email'] ?? ''}'.trim().toLowerCase();
    final password = '${b['password'] ?? ''}';
    final usuario = s.usuarios.where((u) => u['email'] == email).firstOrNull;
    // Los usuarios de ejemplo usan la clave demo; los que activaron su cuenta, la suya.
    final clave = usuario?['password'] ?? s.passwordDemo;
    // Mismo mensaje si el correo no existe o la clave es incorrecta:
    // así no se revela qué correos están registrados.
    if (usuario == null || password != clave) {
      throw const ApiException('Correo o contraseña incorrectos.', codigo: 401);
    }
    if (usuario['activo'] != true) {
      throw const ApiException(
        'Tu usuario está desactivado. Contacta al administrador de tu empresa.',
        codigo: 403,
      );
    }
    if (usuario['pendiente'] == true) {
      throw const ApiException(
        'Tu cuenta aún no está activada. Usa el código que te llegó por correo.',
        codigo: 403,
      );
    }
    final empresa = s.empresaPorId(usuario['tenant_id'] as String?);
    if (empresa == null || empresa['activa'] != true) {
      throw const ApiException(
        'Tu empresa está suspendida. Contacta al equipo de Ítaca.',
        codigo: 403,
      );
    }
    if (empresa['plataforma'] != true) {
      final fin = DateTime.tryParse('${(empresa['licencia'] as Map?)?['fin']}');
      final hoy = s.reloj();
      if (fin == null || DateTime(hoy.year, hoy.month, hoy.day).isAfter(fin)) {
        throw const ApiException(
          'La licencia de tu empresa no está vigente. Contacta al equipo de Ítaca.',
          codigo: 403,
        );
      }
    }
    usuario['ultimo_acceso'] = s.ahoraIso();
    return s.emitirSesion(usuario);
  }

  // ------------------------------------------------------------ Protegidas

  static Future<MockRespuesta?> protegida(
    MockServidor s,
    MockPeticion p,
    List<String> seg,
    MockContexto ctx,
  ) async {
    switch ((p.metodo, seg)) {
      case ('GET', ['tenants']):
        ctx.exigir(Modulo.empresas);
        return MockRespuesta(_listarEmpresas(s, p));
      case ('POST', ['tenants']):
        ctx.exigir(Modulo.empresas);
        return MockRespuesta(_crearEmpresa(s, p.cuerpo));
      case ('POST', ['tenants', final id, 'administrador']):
        ctx.exigir(Modulo.empresas);
        return MockRespuesta(_asignarAdmin(s, id, p.cuerpo, ctx));
      case ('PUT', ['tenants', final id, 'licencia']):
        ctx.exigir(Modulo.empresas);
        return MockRespuesta(_registrarLicencia(s, id, p.cuerpo));
      case ('GET', ['usuarios']):
        ctx.exigir(Modulo.usuarios);
        return MockRespuesta(_listarUsuarios(s, p, ctx));
      case ('POST', ['usuarios']):
        ctx.exigir(Modulo.usuarios);
        return MockRespuesta(_crearUsuario(s, p.cuerpo, ctx));
      case ('PATCH', ['usuarios', final id]):
        ctx.exigir(Modulo.usuarios);
        return MockRespuesta(_editarUsuario(s, id, p.cuerpo, ctx));
    }
    return null;
  }

  // ------------------------------------------------------------ Empresas

  static Map<String, dynamic> _empresaSalida(MockServidor s, Map<String, dynamic> e) {
    final suyos = s.usuarios.where((u) => u['tenant_id'] == e['id']).toList();
    final admins = suyos.where((u) => u['rol'] == Rol.adminEmpresa.valorApi && u['activo'] == true);
    final admin = admins.isEmpty ? null : admins.last;
    return {
      'id': e['id'],
      'nombre': e['nombre'],
      'ruc': e['ruc'],
      'activa': e['activa'],
      'administrador': admin == null
          ? null
          : {'id': admin['id'], 'nombre': admin['nombre'], 'email': admin['email']},
      'licencia': e['licencia'],
      'usuarios_activos': suyos.where((u) => u['activo'] == true).length,
      'created_at': e['created_at'],
    };
  }

  static Map<String, dynamic> _listarEmpresas(MockServidor s, MockPeticion p) {
    final q = p.q('q')?.toLowerCase();
    final lista = s.empresas
        .where((e) => e['plataforma'] != true)
        .where((e) =>
            q == null ||
            '${e['nombre']}'.toLowerCase().contains(q) ||
            '${e['ruc']}'.contains(q))
        .map((e) => _empresaSalida(s, e))
        .toList()
      ..sort((a, b) => '${a['nombre']}'.compareTo('${b['nombre']}'));
    return paginar(lista, p);
  }

  static Map<String, dynamic> _empresa(MockServidor s, String id) {
    final e = s.empresaPorId(id);
    if (e == null || e['plataforma'] == true) {
      throw const ApiException('Empresa no encontrada.', codigo: 404);
    }
    return e;
  }

  static Map<String, dynamic> _crearEmpresa(MockServidor s, Map<String, dynamic> b) {
    final nombre = '${b['nombre'] ?? ''}'.trim();
    final ruc = '${b['ruc'] ?? ''}'.trim();
    final eNombre = Validadores.nombre(nombre, que: 'el nombre de la empresa');
    if (eNombre != null) throw invalido(eNombre, campo: 'nombre');
    final eRuc = Validadores.ruc(ruc);
    if (eRuc != null) throw invalido(eRuc, campo: 'ruc');
    if (s.empresas.any((e) => e['ruc'] == ruc)) {
      throw ApiException('Ya existe una empresa con el RUC $ruc.', codigo: 409);
    }
    final e = {
      'id': s.uuid(),
      'nombre': nombre,
      'ruc': ruc,
      'activa': true,
      'licencia': null,
      'created_at': s.ahoraIso(),
    };
    s.empresas.add(e);
    return _empresaSalida(s, e);
  }

  static Map<String, dynamic> _asignarAdmin(
    MockServidor s,
    String empresaId,
    Map<String, dynamic> b,
    MockContexto ctx,
  ) {
    final e = _empresa(s, empresaId);
    final nombre = '${b['nombre'] ?? ''}'.trim();
    final email = '${b['email'] ?? ''}'.trim().toLowerCase();
    final eNombre = Validadores.nombre(nombre);
    if (eNombre != null) throw invalido(eNombre, campo: 'nombre');
    final eEmail = Validadores.email(email);
    if (eEmail != null) throw invalido(eEmail, campo: 'email');
    if (s.usuarios.any((u) => u['email'] == email)) {
      throw const ApiException('Ya existe un usuario con ese correo.', codigo: 409);
    }
    s.usuarios.add({
      'id': s.nuevoId('u'),
      'nombre': nombre,
      'email': email,
      'rol': Rol.adminEmpresa.valorApi,
      'tenant_id': e['id'],
      'activo': true,
    });
    return _empresaSalida(s, e);
  }

  static Map<String, dynamic> _registrarLicencia(
    MockServidor s,
    String empresaId,
    Map<String, dynamic> b,
  ) {
    final e = _empresa(s, empresaId);
    const planes = ['basico', 'profesional', 'empresarial'];
    if (!planes.contains(b['plan'])) throw invalido('Plan inválido.', campo: 'plan');
    final max = b['max_usuarios'];
    if (max is! int || max < 1 || max > 10000) {
      throw invalido('El máximo de usuarios debe estar entre 1 y 10 000.', campo: 'max_usuarios');
    }
    final inicio = DateTime.tryParse('${b['inicio']}');
    final fin = DateTime.tryParse('${b['fin']}');
    if (inicio == null || fin == null) throw invalido('Fechas inválidas.', campo: 'fin');
    if (!fin.isAfter(inicio)) {
      throw invalido('La fecha de fin debe ser posterior a la de inicio.', campo: 'fin');
    }
    final activos =
        s.usuarios.where((u) => u['tenant_id'] == e['id'] && u['activo'] == true).length;
    if (max < activos) {
      throw invalido(
        'La empresa ya tiene $activos usuarios activos: el máximo no puede ser menor.',
        campo: 'max_usuarios',
      );
    }
    e['licencia'] = {'plan': b['plan'], 'max_usuarios': max, 'inicio': b['inicio'], 'fin': b['fin']};
    return _empresaSalida(s, e);
  }

  // ------------------------------------------------------------ Usuarios

  static Map<String, dynamic> _listarUsuarios(MockServidor s, MockPeticion p, MockContexto ctx) {
    final q = p.q('q')?.toLowerCase();
    final rol = p.q('rol');
    final lista = s.usuarios
        .where((u) => u['tenant_id'] == ctx.tenantId)
        .where((u) => rol == null || u['rol'] == rol)
        .where((u) =>
            q == null ||
            '${u['nombre']}'.toLowerCase().contains(q) ||
            '${u['email']}'.contains(q))
        .map(MockServidor.usuarioPublico)
        .toList()
      ..sort((a, b) => '${a['nombre']}'.compareTo('${b['nombre']}'));
    return paginar(lista, p);
  }

  /// 409 si la licencia no permite un usuario activo más.
  static void _validarCupo(MockServidor s, String tenantId) {
    final licencia = s.empresaPorId(tenantId)?['licencia'] as Map?;
    if (licencia == null) {
      throw const ApiException('La empresa no tiene una licencia registrada.', codigo: 409);
    }
    final max = licencia['max_usuarios'] as int;
    final activos =
        s.usuarios.where((u) => u['tenant_id'] == tenantId && u['activo'] == true).length;
    if (activos >= max) {
      throw ApiException(
        'Se alcanzó el máximo de $max usuarios activos de la licencia. '
        'Desactiva un usuario o amplía la licencia.',
        codigo: 409,
      );
    }
  }

  static Rol _rolAsignable(Object? valor, MockContexto ctx) {
    final rol = Rol.values.where((r) => r.valorApi == valor).firstOrNull;
    if (rol == null) throw invalido('Rol inválido.', campo: 'rol');
    if (!Permisos.rolesAsignables(ctx.rol).contains(rol)) {
      throw const ApiException('No puedes asignar ese rol.', codigo: 403);
    }
    return rol;
  }

  static Map<String, dynamic> _crearUsuario(
    MockServidor s,
    Map<String, dynamic> b,
    MockContexto ctx,
  ) {
    final nombre = '${b['nombre'] ?? ''}'.trim();
    final email = '${b['email'] ?? ''}'.trim().toLowerCase();
    final eNombre = Validadores.nombre(nombre);
    if (eNombre != null) throw invalido(eNombre, campo: 'nombre');
    final eEmail = Validadores.email(email);
    if (eEmail != null) throw invalido(eEmail, campo: 'email');
    final rol = _rolAsignable(b['rol'], ctx);
    final unidad = _unidad(b, rol);
    if (s.usuarios.any((u) => u['email'] == email)) {
      throw const ApiException('Ya existe un usuario con ese correo.', codigo: 409);
    }
    _validarCupo(s, ctx.tenantId);
    final u = {
      'id': s.nuevoId('u'),
      'nombre': nombre,
      'email': email,
      'rol': rol.valorApi,
      'tenant_id': ctx.tenantId,
      'activo': true,
      'unidad_id': unidad,
      // Entra recién cuando active su cuenta con el código del correo.
      'pendiente': true,
    };
    s.usuarios.add(u);
    s.invitar(u['id'] as String);
    return MockServidor.usuarioPublico(u);
  }

  /// Solo el Gerente de Unidad tiene unidad (422 para otro rol).
  static int? _unidad(Map<String, dynamic> b, Rol rol) {
    final valor = b['unidad_id'];
    if (valor == null) return null;
    if (valor is! int || valor < 1) throw invalido('Unidad inválida.', campo: 'unidad_id');
    if (rol != Rol.gerenteUnidad) {
      throw invalido('Solo el Gerente de Unidad puede tener una unidad asignada.', campo: 'unidad_id');
    }
    return valor;
  }

  static Map<String, dynamic> _editarUsuario(
    MockServidor s,
    String id,
    Map<String, dynamic> b,
    MockContexto ctx,
  ) {
    final u = s.usuarioPorId(id);
    // Un usuario de otra empresa "no existe" para quien consulta (aislamiento).
    if (u == null || u['tenant_id'] != ctx.tenantId) {
      throw const ApiException('Usuario no encontrado.', codigo: 404);
    }
    final esUnoMismo = u['id'] == ctx.usuario['id'];
    final nuevoRol = b.containsKey('rol') ? _rolAsignable(b['rol'], ctx) : null;
    final activo = b['activo'];
    if (activo != null && activo is! bool) throw invalido('Valor inválido.', campo: 'activo');

    if (esUnoMismo && (nuevoRol != null || activo == false)) {
      throw invalido('No puedes cambiar tu propio rol ni desactivar tu propio usuario.');
    }

    final dejaDeSerAdmin = u['rol'] == Rol.adminEmpresa.valorApi &&
        u['activo'] == true &&
        ((nuevoRol != null && nuevoRol != Rol.adminEmpresa) || activo == false);
    if (dejaDeSerAdmin) {
      final otrosAdmins = s.usuarios.where((x) =>
          x['tenant_id'] == ctx.tenantId &&
          x['id'] != u['id'] &&
          x['rol'] == Rol.adminEmpresa.valorApi &&
          x['activo'] == true);
      if (otrosAdmins.isEmpty) {
        throw invalido('La empresa debe tener al menos un Admin de Empresa activo.');
      }
    }

    if (activo == true && u['activo'] != true) _validarCupo(s, ctx.tenantId);

    final rolFinal = nuevoRol ?? Rol.desdeApi(u['rol'] as String?);
    if (b.containsKey('unidad_id')) {
      u['unidad_id'] = _unidad(b, rolFinal);
    } else if (rolFinal != Rol.gerenteUnidad) {
      // Al dejar de ser gerente pierde la unidad (igual que el backend).
      u['unidad_id'] = null;
    }
    if (nuevoRol != null) u['rol'] = nuevoRol.valorApi;
    if (activo is bool) {
      u['activo'] = activo;
      if (!activo) s.revocarSesionesDe(u['id'] as String);
    }
    return MockServidor.usuarioPublico(u);
  }
}
