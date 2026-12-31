import '../domain/indicadores.dart';
import '../domain/indicadores_repository.dart';

/// Datos de ejemplo alineados al contrato de S9-2 (`ejemplo_indicadores.json`),
/// hasta que los endpoints reales estén en `develop`.
class IndicadoresRepositoryMemoria implements IndicadoresRepository {
  IndicadoresRepositoryMemoria({
    this.demora = const Duration(milliseconds: 250),
  });

  final Duration demora;

  static final _convocatorias = <IndicadorConvocatoria>[
    IndicadorConvocatoria(
      convocatoriaId: '00000000-0000-0000-0000-000000000001',
      titulo: 'Analista de Contenidos',
      estado: 'cerrada',
      postulantes: 8,
      evaluados: 8,
      cumplenMinimos: 5,
      revisados: 6,
      pasan: 4,
      enTerna: 3,
      ternaEn: DateTime.utc(2026, 12, 19, 21),
      diasSolicitudATerna: 18.5,
      diasPublicacionATerna: 14.5,
    ),
    const IndicadorConvocatoria(
      convocatoriaId: '00000000-0000-0000-0000-000000000002',
      titulo: 'Asesor de Atención al Cliente',
      estado: 'publicada',
      postulantes: 6,
      evaluados: 4,
      cumplenMinimos: 2,
      revisados: 0,
      pasan: 0,
      enTerna: 0,
    ),
    const IndicadorConvocatoria(
      convocatoriaId: '00000000-0000-0000-0000-000000000003',
      titulo: 'Diseñador Gráfico',
      estado: 'publicada',
      postulantes: 0,
      evaluados: 0,
      cumplenMinimos: 0,
      revisados: 0,
      pasan: 0,
      enTerna: 0,
    ),
  ];

  static const _fuentesTotales = <IndicadorFuente>[
    IndicadorFuente(
      fuente: 'linkedin',
      postulantes: 6,
      evaluados: 5,
      cumplenMinimos: 4,
      porcentajeCumplen: 80.0,
      puntajePromedio: 71.4,
      enTerna: 2,
      pocosDatos: false,
    ),
    IndicadorFuente(
      fuente: 'facebook',
      postulantes: 6,
      evaluados: 6,
      cumplenMinimos: 2,
      porcentajeCumplen: 33.3,
      puntajePromedio: 48.7,
      enTerna: 1,
      pocosDatos: false,
    ),
    IndicadorFuente(
      fuente: 'directo',
      postulantes: 1,
      evaluados: 1,
      cumplenMinimos: 1,
      porcentajeCumplen: 100.0,
      puntajePromedio: 58.0,
      enTerna: 0,
      pocosDatos: true,
    ),
    IndicadorFuente(
      fuente: 'bolsa',
      postulantes: 1,
      evaluados: 0,
      cumplenMinimos: 0,
      porcentajeCumplen: null,
      puntajePromedio: null,
      enTerna: 0,
      pocosDatos: true,
    ),
  ];

  static const _fuentesPorConvocatoria = <String, List<IndicadorFuente>>{
    '00000000-0000-0000-0000-000000000001': [
      IndicadorFuente(
        fuente: 'linkedin',
        postulantes: 4,
        evaluados: 4,
        cumplenMinimos: 3,
        porcentajeCumplen: 75.0,
        puntajePromedio: 76.0,
        enTerna: 2,
        pocosDatos: true,
      ),
      IndicadorFuente(
        fuente: 'facebook',
        postulantes: 4,
        evaluados: 4,
        cumplenMinimos: 2,
        porcentajeCumplen: 50.0,
        puntajePromedio: 54.0,
        enTerna: 1,
        pocosDatos: true,
      ),
    ],
    '00000000-0000-0000-0000-000000000002': [
      IndicadorFuente(
        fuente: 'linkedin',
        postulantes: 2,
        evaluados: 1,
        cumplenMinimos: 1,
        porcentajeCumplen: 100.0,
        puntajePromedio: 53.0,
        enTerna: 0,
        pocosDatos: true,
      ),
      IndicadorFuente(
        fuente: 'facebook',
        postulantes: 2,
        evaluados: 2,
        cumplenMinimos: 0,
        porcentajeCumplen: 0.0,
        puntajePromedio: 38.0,
        enTerna: 0,
        pocosDatos: true,
      ),
      IndicadorFuente(
        fuente: 'directo',
        postulantes: 1,
        evaluados: 1,
        cumplenMinimos: 1,
        porcentajeCumplen: 100.0,
        puntajePromedio: 58.0,
        enTerna: 0,
        pocosDatos: true,
      ),
      IndicadorFuente(
        fuente: 'bolsa',
        postulantes: 1,
        evaluados: 0,
        cumplenMinimos: 0,
        porcentajeCumplen: null,
        puntajePromedio: null,
        enTerna: 0,
        pocosDatos: true,
      ),
    ],
    '00000000-0000-0000-0000-000000000003': [],
  };

  @override
  Future<TableroIndicadores> obtener({
    FiltroIndicadores filtro = const FiltroIndicadores(),
  }) async {
    if (demora > Duration.zero) {
      await Future<void>.delayed(demora);
    }

    final id = filtro.convocatoriaId;
    if (id == null || id.isEmpty) {
      return TableroIndicadores(
        resumen: _resumenDe(_convocatorias),
        convocatorias: List<IndicadorConvocatoria>.unmodifiable(_convocatorias),
        fuentes: _fuentesTotales,
      );
    }

    final filtradas = _convocatorias
        .where((c) => c.convocatoriaId == id)
        .toList(growable: false);
    final fuentes = _fuentesPorConvocatoria[id] ?? const <IndicadorFuente>[];
    return TableroIndicadores(
      resumen: _resumenDe(filtradas),
      convocatorias: filtradas,
      fuentes: fuentes,
    );
  }

  static ResumenIndicadores _resumenDe(List<IndicadorConvocatoria> lista) {
    final postulantes = lista.fold(0, (s, c) => s + c.postulantes);
    final conTernaList = lista.where((c) => c.enTerna > 0).toList();
    final solDias = [
      for (final c in conTernaList)
        if (c.diasSolicitudATerna != null) c.diasSolicitudATerna!,
    ];
    final pubDias = [
      for (final c in conTernaList)
        if (c.diasPublicacionATerna != null) c.diasPublicacionATerna!,
    ];
    double? promedio(List<double> valores) => valores.isEmpty
        ? null
        : valores.reduce((a, b) => a + b) / valores.length;

    return ResumenIndicadores(
      convocatorias: lista.length,
      postulantes: postulantes,
      conTerna: conTernaList.length,
      diasSolicitudATerna: promedio(solDias),
      diasPublicacionATerna: promedio(pubDias),
    );
  }
}
