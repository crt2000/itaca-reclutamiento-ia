/// Error de una fila del archivo (la fila 1 es la cabecera).
class ErrorFila {
  const ErrorFila({required this.fila, required this.columna, required this.motivo});

  final int fila;
  final String columna;
  final String motivo;
}

/// Fila leída del archivo, tal como la entiende el backend.
class FilaImportada {
  const FilaImportada({
    required this.fila,
    required this.valido,
    required this.datos,
    this.accion,
  });

  final int fila;
  final bool valido;

  /// 'crear', 'actualizar' o null (fila que solo define un área).
  final String? accion;

  /// Columna -> valor (mismas columnas que la plantilla oficial).
  final Map<String, String> datos;

  String dato(String columna) => datos[columna] ?? '';
}

class ResumenLote {
  const ResumenLote({
    required this.totalFilas,
    required this.filasValidas,
    required this.filasConErrores,
    required this.totalErrores,
    required this.areasACrear,
    required this.puestosACrear,
    required this.puestosAActualizar,
  });

  final int totalFilas;
  final int filasValidas;
  final int filasConErrores;
  final int totalErrores;
  final List<String> areasACrear;
  final int puestosACrear;
  final int puestosAActualizar;
}

enum EstadoLote {
  vistaPrevia('vista_previa'),
  confirmado('confirmado'),
  rechazado('rechazado');

  const EstadoLote(this.valorApi);

  final String valorApi;

  static EstadoLote desdeApi(String? v) =>
      EstadoLote.values.firstWhere((e) => e.valorApi == v, orElse: () => EstadoLote.vistaPrevia);
}

/// Resultado de subir un archivo: vista previa (nada guardado) o carga confirmada.
class LoteImportacion {
  const LoteImportacion({
    required this.id,
    required this.archivoNombre,
    required this.formato,
    required this.estado,
    required this.resumen,
    required this.errores,
    required this.filas,
    this.creadoEn,
    this.confirmadoEn,
  });

  final String id;
  final String archivoNombre;
  final String formato;
  final EstadoLote estado;
  final ResumenLote resumen;
  final List<ErrorFila> errores;
  final List<FilaImportada> filas;
  final DateTime? creadoEn;
  final DateTime? confirmadoEn;

  bool get tieneErrores => errores.isNotEmpty;

  /// Solo se confirma una vista previa sin errores (la carga es todo o nada).
  bool get sePuedeConfirmar => estado == EstadoLote.vistaPrevia && !tieneErrores;

  /// Errores agrupados por número de fila.
  Map<int, List<ErrorFila>> get erroresPorFila {
    final r = <int, List<ErrorFila>>{};
    for (final e in errores) {
      (r[e.fila] ??= []).add(e);
    }
    return r;
  }
}
