/// Métricas generales del proceso de selección.
class ResumenIndicadores {
  const ResumenIndicadores({
    required this.convocatorias,
    required this.postulantes,
    required this.conTerna,
    this.diasSolicitudATerna,
    this.diasPublicacionATerna,
  });

  final int convocatorias;
  final int postulantes;
  final int conTerna;
  final double? diasSolicitudATerna;
  final double? diasPublicacionATerna;
}

/// Indicadores de una convocatoria específica.
class IndicadorConvocatoria {
  const IndicadorConvocatoria({
    required this.convocatoriaId,
    required this.titulo,
    required this.estado,
    required this.postulantes,
    required this.evaluados,
    required this.cumplenMinimos,
    required this.revisados,
    required this.pasan,
    required this.enTerna,
    this.ternaEn,
    this.diasSolicitudATerna,
    this.diasPublicacionATerna,
  });

  final String convocatoriaId;
  final String titulo;
  final String estado;
  final int postulantes;
  final int evaluados;
  final int cumplenMinimos;
  final int revisados;
  final int pasan;
  final int enTerna;
  final DateTime? ternaEn;
  final double? diasSolicitudATerna;
  final double? diasPublicacionATerna;
}

/// Indicadores agrupados por fuente de llegada (`?f=` del enlace público).
class IndicadorFuente {
  const IndicadorFuente({
    required this.fuente,
    required this.postulantes,
    required this.evaluados,
    required this.cumplenMinimos,
    required this.pocosDatos,
    this.porcentajeCumplen,
    this.puntajePromedio,
    required this.enTerna,
  });

  final String fuente;
  final int postulantes;
  final int evaluados;
  final int cumplenMinimos;
  final double? porcentajeCumplen;
  final double? puntajePromedio;
  final int enTerna;
  final bool pocosDatos;

  String get etiquetaFuente => switch (fuente.toLowerCase()) {
        'linkedin' => 'LinkedIn',
        'facebook' => 'Facebook',
        'instagram' => 'Instagram',
        'whatsapp' => 'WhatsApp',
        'bolsa' => 'Bolsa de trabajo',
        'correo' => 'Correo',
        'directo' => 'Enlace directo',
        _ => fuente,
      };
}

/// Respuesta completa del tablero de indicadores (S9-2 / S9-5).
class TableroIndicadores {
  const TableroIndicadores({
    required this.resumen,
    required this.convocatorias,
    required this.fuentes,
  });

  final ResumenIndicadores resumen;
  final List<IndicadorConvocatoria> convocatorias;
  final List<IndicadorFuente> fuentes;
}

/// Filtros opcionales para consultar los indicadores.
class FiltroIndicadores {
  const FiltroIndicadores({
    this.convocatoriaId,
    this.desde,
    this.hasta,
  });

  final String? convocatoriaId;
  final DateTime? desde;
  final DateTime? hasta;
}
