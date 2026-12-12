import 'rol.dart';

class Usuario {
  const Usuario({
    required this.id,
    required this.nombre,
    required this.email,
    required this.rol,
    required this.tenantId,
    this.activo = true,
    this.ultimoAcceso,
    this.unidadId,
  });

  final String id;
  final String nombre;
  final String email;
  final Rol rol;
  final String tenantId;
  final bool activo;
  final DateTime? ultimoAcceso;

  /// Unidad de negocio que valida (solo el Gerente de Unidad). Sin unidad,
  /// el gerente puede entrar pero no puede validar el organigrama.
  final int? unidadId;

  /// "Ana Torres" -> "AT".
  String get iniciales {
    final partes = nombre.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    return partes.take(2).map((p) => p[0].toUpperCase()).join();
  }

  Usuario copyWith({Rol? rol, bool? activo, DateTime? ultimoAcceso}) => Usuario(
        id: id,
        nombre: nombre,
        email: email,
        rol: rol ?? this.rol,
        tenantId: tenantId,
        activo: activo ?? this.activo,
        ultimoAcceso: ultimoAcceso ?? this.ultimoAcceso,
        unidadId: unidadId,
      );
}
