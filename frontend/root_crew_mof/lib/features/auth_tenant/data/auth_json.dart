import '../../../core/utils/json_lectura.dart';
import '../domain/entities/empresa.dart';
import '../domain/entities/rol.dart';
import '../domain/entities/sesion.dart';
import '../domain/entities/usuario.dart';

/// JSON del contrato auth_tenant <-> entidades.
class AuthJson {
  AuthJson._();

  static Usuario usuario(Map<String, dynamic> j) => Usuario(
        id: JsonLectura.texto(j['id']),
        nombre: JsonLectura.texto(j['nombre']),
        email: JsonLectura.texto(j['email']),
        rol: Rol.desdeApi(j['rol'] as String?),
        tenantId: JsonLectura.texto(j['tenant_id']),
        activo: j['activo'] as bool? ?? true,
        ultimoAcceso: JsonLectura.fecha(j['ultimo_acceso']),
        unidadId: j['unidad_id'] == null ? null : JsonLectura.entero(j['unidad_id']),
      );

  /// Respuesta de /auth/login y /auth/refresh.
  static Sesion sesion(Map<String, dynamic> j, {DateTime? ahora}) {
    final segundos = JsonLectura.entero(j['expires_in'], porDefecto: 900);
    final tenant = JsonLectura.mapa(j['tenant']);
    return Sesion(
      usuario: usuario(JsonLectura.mapa(j['usuario'])),
      tenantNombre: JsonLectura.texto(tenant['nombre']),
      accessToken: JsonLectura.texto(j['access_token']),
      refreshToken: JsonLectura.texto(j['refresh_token']),
      expiraEn: (ahora ?? DateTime.now()).add(Duration(seconds: segundos)),
    );
  }

  static Licencia? licencia(Object? valor) {
    if (valor is! Map) return null;
    final j = JsonLectura.mapa(valor);
    final inicio = JsonLectura.fecha(j['inicio']);
    final fin = JsonLectura.fecha(j['fin']);
    if (inicio == null || fin == null) return null;
    return Licencia(
      plan: PlanLicencia.desdeApi(j['plan'] as String?),
      maxUsuarios: JsonLectura.entero(j['max_usuarios']),
      inicio: inicio,
      fin: fin,
    );
  }

  static Empresa empresa(Map<String, dynamic> j) {
    final admin = j['administrador'];
    return Empresa(
      id: JsonLectura.texto(j['id']),
      nombre: JsonLectura.texto(j['nombre']),
      ruc: JsonLectura.texto(j['ruc']),
      activa: j['activa'] as bool? ?? true,
      administrador: admin is Map
          ? AdministradorEmpresa(
              id: JsonLectura.texto(admin['id']),
              nombre: JsonLectura.texto(admin['nombre']),
              email: JsonLectura.texto(admin['email']),
            )
          : null,
      licencia: licencia(j['licencia']),
      usuariosActivos: JsonLectura.entero(j['usuarios_activos']),
      creadoEn: JsonLectura.fecha(j['created_at']),
    );
  }

  /// Acepta una página `{items, total, ...}` o una lista simple.
  static List<Map<String, dynamic>> items(Object? respuesta) =>
      respuesta is Map ? JsonLectura.lista(respuesta['items']) : JsonLectura.lista(respuesta);
}
