String _dos(int n) => n.toString().padLeft(2, '0');

/// 31/12/2026
String formatearFecha(DateTime? fecha) {
  if (fecha == null) return '—';
  return '${_dos(fecha.day)}/${_dos(fecha.month)}/${fecha.year}';
}

/// "1 usuario", "3 usuarios".
String plural(int n, String singular, [String? pluralTexto]) =>
    '$n ${n == 1 ? singular : (pluralTexto ?? '${singular}s')}';
