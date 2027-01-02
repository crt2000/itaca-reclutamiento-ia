/// Validaciones de formularios de acceso, empresas y usuarios.
/// Devuelven el mensaje de error o null si el valor es válido.
class Validadores {
  Validadores._();

  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');
  static final _ruc = RegExp(r'^(10|15|17|20)\d{9}$');

  static String? email(String? valor) {
    final v = valor?.trim() ?? '';
    if (v.isEmpty) return 'Ingresa tu correo.';
    if (v.length > 254 || !_email.hasMatch(v)) return 'Ingresa un correo válido (ej.: nombre@empresa.com).';
    return null;
  }

  static String? password(String? valor) {
    if (valor == null || valor.isEmpty) return 'Ingresa tu contraseña.';
    return null;
  }

  /// Contraseña nueva: mismo mínimo y máximo que el backend (12 a 128).
  static String? passwordNueva(String? valor) {
    final v = valor ?? '';
    if (v.isEmpty) return 'Crea una contraseña.';
    if (v.length < 12) return 'Debe tener al menos 12 caracteres.';
    if (v.length > 128) return 'Máximo 128 caracteres.';
    return null;
  }

  /// Código de activación que llega por correo.
  static String? codigoActivacion(String? valor) {
    final v = valor?.trim() ?? '';
    if (v.isEmpty) return 'Pega el código que te llegó por correo.';
    if (v.length < 20 || v.length > 256) return 'El código no es válido. Cópialo completo del correo.';
    return null;
  }

  static String? nombre(String? valor, {String que = 'el nombre'}) {
    final v = valor?.trim() ?? '';
    if (v.isEmpty) return 'Ingresa $que.';
    if (v.length < 3) return 'Debe tener al menos 3 caracteres.';
    if (v.length > 120) return 'Máximo 120 caracteres.';
    return null;
  }

  /// RUC peruano: 11 dígitos que empiezan con 10, 15, 17 o 20.
  static String? ruc(String? valor) {
    final v = valor?.trim() ?? '';
    if (v.isEmpty) return 'Ingresa el RUC.';
    if (!_ruc.hasMatch(v)) return 'El RUC tiene 11 dígitos y empieza con 10, 15, 17 o 20.';
    return null;
  }

  static String? maxUsuarios(String? valor) {
    final n = int.tryParse(valor?.trim() ?? '');
    if (n == null) return 'Ingresa un número.';
    if (n < 1 || n > 10000) return 'Entre 1 y 10 000.';
    return null;
  }
}
