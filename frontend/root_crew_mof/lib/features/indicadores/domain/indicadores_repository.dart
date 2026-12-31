import 'indicadores.dart';

/// Error al consultar los indicadores del proceso.
class IndicadoresException implements Exception {
  const IndicadoresException(this.mensaje, {this.codigo});

  final String mensaje;
  final int? codigo;
}

/// Fuente de datos para el tablero de indicadores (S9-5).
abstract interface class IndicadoresRepository {
  Future<TableroIndicadores> obtener({
    FiltroIndicadores filtro = const FiltroIndicadores(),
  });
}
