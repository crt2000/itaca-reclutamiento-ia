String _dos(int n) => n.toString().padLeft(2, '0');

/// 03/12/2026 19:57
String formatearFechaHora(DateTime? fecha) {
  if (fecha == null) return '—';
  final f = fecha.toLocal();
  return '${_dos(f.day)}/${_dos(f.month)}/${f.year} ${_dos(f.hour)}:${_dos(f.minute)}';
}
