import '../../../core/network/api_cliente.dart';
import '../../../core/utils/json_lectura.dart';
import '../domain/entities/empresa.dart';
import '../domain/entities/rol.dart';
import '../domain/entities/sesion.dart';
import '../domain/entities/usuario.dart';
import '../domain/repositories/auth_tenant_repositories.dart';
import 'auth_json.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._api);

  final ApiCliente _api;

  @override
  Future<Sesion> iniciarSesion({required String email, required String password}) async {
    final r = await _api.post(
      Rutas.login,
      body: {'email': email.trim().toLowerCase(), 'password': password},
    );
    return AuthJson.sesion(JsonLectura.mapa(r));
  }

  @override
  Future<Sesion> renovar(Sesion sesion) async {
    final r = await _api.post(Rutas.refresh, body: {'refresh_token': sesion.refreshToken});
    return AuthJson.sesion(JsonLectura.mapa(r));
  }

  @override
  Future<void> cerrarSesion(Sesion sesion) =>
      _api.post(Rutas.logout, body: {'refresh_token': sesion.refreshToken});

  @override
  Future<void> activarCuenta({required String codigo, required String password}) =>
      _api.post(Rutas.activar, body: {'token': codigo.trim(), 'password': password});
}

class EmpresasRepositoryImpl implements EmpresasRepository {
  EmpresasRepositoryImpl(this._api);

  final ApiCliente _api;

  @override
  Future<List<Empresa>> listar({String? texto}) async {
    final r = await _api.get(Rutas.empresas, query: {'q': texto, 'size': 100});
    return AuthJson.items(r).map(AuthJson.empresa).toList();
  }

  @override
  Future<Empresa> crear(NuevaEmpresa datos) async {
    final r = await _api.post(
      Rutas.empresas,
      body: {'nombre': datos.nombre.trim(), 'ruc': datos.ruc.trim()},
    );
    return AuthJson.empresa(JsonLectura.mapa(r));
  }

  @override
  Future<Empresa> asignarAdministrador(String empresaId, NuevoAdministrador datos) async {
    final r = await _api.post(
      Rutas.administrador(empresaId),
      body: {'nombre': datos.nombre.trim(), 'email': datos.email.trim().toLowerCase()},
    );
    return AuthJson.empresa(JsonLectura.mapa(r));
  }

  @override
  Future<Empresa> registrarLicencia(String empresaId, DatosLicencia datos) async {
    final r = await _api.put(
      Rutas.licencia(empresaId),
      body: {
        'plan': datos.plan.valorApi,
        'max_usuarios': datos.maxUsuarios,
        'inicio': JsonLectura.soloFecha(datos.inicio),
        'fin': JsonLectura.soloFecha(datos.fin),
      },
    );
    return AuthJson.empresa(JsonLectura.mapa(r));
  }
}

class UsuariosRepositoryImpl implements UsuariosRepository {
  UsuariosRepositoryImpl(this._api);

  final ApiCliente _api;

  @override
  Future<List<Usuario>> listar({String? texto, Rol? rol}) async {
    final r = await _api.get(
      Rutas.usuarios,
      query: {'q': texto, 'rol': rol?.valorApi, 'size': 100},
    );
    return AuthJson.items(r).map(AuthJson.usuario).toList();
  }

  @override
  Future<Usuario> crear(NuevoUsuario datos) async {
    final r = await _api.post(
      Rutas.usuarios,
      body: {
        'nombre': datos.nombre.trim(),
        'email': datos.email.trim().toLowerCase(),
        'rol': datos.rol.valorApi,
        // El backend solo acepta unidad para el Gerente de Unidad.
        if (datos.rol == Rol.gerenteUnidad && datos.unidadId != null) 'unidad_id': datos.unidadId,
      },
    );
    return AuthJson.usuario(JsonLectura.mapa(r));
  }

  @override
  Future<Usuario> cambiarRol(String usuarioId, Rol rol) async {
    final r = await _api.patch(Rutas.usuario(usuarioId), body: {'rol': rol.valorApi});
    return AuthJson.usuario(JsonLectura.mapa(r));
  }

  @override
  Future<Usuario> cambiarEstado(String usuarioId, {required bool activo}) async {
    final r = await _api.patch(Rutas.usuario(usuarioId), body: {'activo': activo});
    return AuthJson.usuario(JsonLectura.mapa(r));
  }

  @override
  Future<Usuario> asignarUnidad(String usuarioId, int? unidadId) async {
    final r = await _api.patch(Rutas.usuario(usuarioId), body: {'unidad_id': unidadId});
    return AuthJson.usuario(JsonLectura.mapa(r));
  }
}
