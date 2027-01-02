/// Lectura tolerante de JSON de la API.
class JsonLectura {
  JsonLectura._();

  static Map<String, dynamic> mapa(Object? valor) =>
      valor is Map ? Map<String, dynamic>.from(valor) : <String, dynamic>{};

  static List<Map<String, dynamic>> lista(Object? valor) =>
      valor is List ? valor.map(mapa).toList() : const [];

  static String texto(Object? valor) => valor == null ? '' : '$valor';

  static String? textoONulo(Object? valor) {
    if (valor == null) return null;
    final t = '$valor';
    return t.isEmpty ? null : t;
  }

  static int entero(Object? valor, {int porDefecto = 0}) => switch (valor) {
        final int n => n,
        final num n => n.toInt(),
        final String s => int.tryParse(s) ?? porDefecto,
        _ => porDefecto,
      };

  static DateTime? fecha(Object? valor) =>
      valor is String && valor.isNotEmpty ? DateTime.tryParse(valor) : null;

  /// Fecha sin hora "2026-12-31".
  static String soloFecha(DateTime f) =>
      '${f.year.toString().padLeft(4, '0')}-${f.month.toString().padLeft(2, '0')}-${f.day.toString().padLeft(2, '0')}';
}
