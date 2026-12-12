import '../entities/empresa.dart';
import '../entities/rol.dart';
import '../entities/sesion.dart';
import '../entities/usuario.dart';

/// Login, renovación y cierre de sesión (POST /api/v1/auth/...).
abstract interface class AuthRepository {
  /// 401 credenciales incorrectas · 403 usuario desactivado o empresa suspendida.
  Future<Sesion> iniciarSesion({required String email, required String password});

  /// Pide un access token nuevo con el refresh token. 401 si el refresh venció.
  Future<Sesion> renovar(Sesion sesion);

  /// Invalida el refresh token en el servidor.
  Future<void> cerrarSesion(Sesion sesion);

  /// Define la contraseña de una cuenta invitada con el código de un solo uso
  /// que llega por correo (vence en 24 h). 401 si el código es inválido,
  /// ya se usó o venció; 422 si la contraseña no cumple el mínimo.
  Future<void> activarCuenta({required String codigo, required String password});
}

class NuevaEmpresa {
  const NuevaEmpresa({required this.nombre, required this.ruc});

  final String nombre;
  final String ruc;
}

class NuevoAdministrador {
  const NuevoAdministrador({required this.nombre, required this.email});

  final String nombre;
  final String email;
}

class DatosLicencia {
  const DatosLicencia({
    required this.plan,
    required this.maxUsuarios,
    required this.inicio,
    required this.fin,
  });

  final PlanLicencia plan;
  final int maxUsuarios;
  final DateTime inicio;
  final DateTime fin;
}

/// Gestión de empresas. Solo Superadmin (403 para los demás roles).
abstract interface class EmpresasRepository {
  Future<List<Empresa>> listar({String? texto});

  Future<Empresa> crear(NuevaEmpresa datos);

  /// Crea el usuario Admin de Empresa (el backend le envía su acceso por correo).
  Future<Empresa> asignarAdministrador(String empresaId, NuevoAdministrador datos);

  Future<Empresa> registrarLicencia(String empresaId, DatosLicencia datos);
}

class NuevoUsuario {
  const NuevoUsuario({
    required this.nombre,
    required this.email,
    required this.rol,
    this.unidadId,
  });

  final String nombre;
  final String email;
  final Rol rol;

  /// Solo para el Gerente de Unidad (se puede asignar después).
  final int? unidadId;
}

/// Unidad de negocio que se puede asignar a un gerente (área raíz activa).
class UnidadNegocio {
  const UnidadNegocio({required this.id, required this.nombre});

  final int id;
  final String nombre;
}

/// Usuarios de la empresa de la sesión (el backend toma la empresa del token).
abstract interface class UsuariosRepository {
  Future<List<Usuario>> listar({String? texto, Rol? rol});

  /// 409 si el correo ya existe o se superó el máximo de usuarios de la licencia.
  Future<Usuario> crear(NuevoUsuario datos);

  Future<Usuario> cambiarRol(String usuarioId, Rol rol);

  Future<Usuario> cambiarEstado(String usuarioId, {required bool activo});

  /// Asigna (o quita, con null) la unidad de un Gerente de Unidad.
  /// 422 si el usuario no es gerente o la unidad no es de la empresa.
  Future<Usuario> asignarUnidad(String usuarioId, int? unidadId);
}
