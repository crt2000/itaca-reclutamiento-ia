import '../domain/indicadores.dart';

/// Mapeo JSON del contrato `GET /api/v1/indicadores` (S9-2).
class IndicadoresJson {
  IndicadoresJson._();

  static TableroIndicadores tablero(Map<String, dynamic> j) {
    final resumenRaw = j['resumen'];
    final convsRaw = j['convocatorias'];
    final fuentesRaw = j['fuentes'];
    return TableroIndicadores(
      resumen: resumen(resumenRaw is Map ? _mapa(resumenRaw) : const {}),
      convocatorias: convsRaw is List
          ? [for (final item in convsRaw) convocatoria(_mapa(item))]
          : const [],
      fuentes: fuentesRaw is List
          ? [for (final item in fuentesRaw) fuente(_mapa(item))]
          : const [],
    );
  }

  static ResumenIndicadores resumen(Map<String, dynamic> j) =>
      ResumenIndicadores(
        convocatorias: _entero(j['convocatorias']),
        postulantes: _entero(j['postulantes']),
        conTerna: _entero(j['con_terna']),
        diasSolicitudATerna: _decimalONulo(j['dias_solicitud_a_terna']),
        diasPublicacionATerna: _decimalONulo(j['dias_publicacion_a_terna']),
      );

  static IndicadorConvocatoria convocatoria(Map<String, dynamic> j) =>
      IndicadorConvocatoria(
        convocatoriaId: '${j['convocatoria_id'] ?? ''}',
        titulo: '${j['titulo'] ?? ''}',
        estado: '${j['estado'] ?? ''}',
        postulantes: _entero(j['postulantes']),
        evaluados: _entero(j['evaluados']),
        cumplenMinimos: _entero(j['cumplen_minimos']),
        revisados: _entero(j['revisados']),
        pasan: _entero(j['pasan']),
        enTerna: _entero(j['en_terna']),
        ternaEn: _fecha(j['terna_en']),
        diasSolicitudATerna: _decimalONulo(j['dias_solicitud_a_terna']),
        diasPublicacionATerna: _decimalONulo(j['dias_publicacion_a_terna']),
      );

  static IndicadorFuente fuente(Map<String, dynamic> j) => IndicadorFuente(
        fuente: '${j['fuente'] ?? 'directo'}',
        postulantes: _entero(j['postulantes']),
        evaluados: _entero(j['evaluados']),
        cumplenMinimos: _entero(j['cumplen_minimos']),
        porcentajeCumplen: _decimalONulo(j['porcentaje_cumplen']),
        puntajePromedio: _decimalONulo(j['puntaje_promedio']),
        enTerna: _entero(j['en_terna']),
        pocosDatos: j['pocos_datos'] as bool? ?? false,
      );

  static Map<String, dynamic> _mapa(dynamic v) =>
      v is Map<String, dynamic> ? v : Map<String, dynamic>.from(v as Map);

  static int _entero(dynamic v) =>
      v is int ? v : (v is num ? v.toInt() : int.tryParse('$v') ?? 0);

  static double? _decimalONulo(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse('$v');
  }

  static DateTime? _fecha(dynamic v) =>
      v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;
}
