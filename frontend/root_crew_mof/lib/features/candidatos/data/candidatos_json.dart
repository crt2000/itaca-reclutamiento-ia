import '../domain/candidato.dart';

/// JSON <-> entidades. Contrato PROPUESTO: docs/candidatos/CONTRATO_API_CANDIDATOS.md.
class CandidatosJson {
  CandidatosJson._();

  static String deConvocatoria(String convocatoriaId) =>
      '/api/v1/convocatorias/$convocatoriaId/candidatos';
  static String candidato(String id) => '/api/v1/candidatos/$id';
  static String cv(String id) => '/api/v1/candidatos/$id/cv';

  static CandidatoResumen resumen(Map<String, dynamic> j) => CandidatoResumen(
        id: '${j['id']}',
        codigo: '${j['codigo'] ?? ''}',
        nombreCompleto: '${j['nombre_completo'] ?? '${j['nombres'] ?? ''} ${j['apellidos'] ?? ''}'}'.trim(),
        decision: DecisionGdh.desdeApi(j['decision'] as String?),
        puntaje: (j['puntaje'] as num?)?.round(),
        cumpleMinimos: j['cumple_minimos'] as bool?,
        postuladoEn: _fecha(j['postulado_en']),
      );

  static Candidato candidatoDesde(Map<String, dynamic> j) {
    final evaluacion = j['evaluacion'];
    final cv = j['cv_estructurado'];
    final respuestas = j['respuestas'];
    return Candidato(
      id: '${j['id']}',
      codigo: '${j['codigo'] ?? ''}',
      convocatoriaId: '${j['convocatoria_id'] ?? ''}',
      puesto: '${j['puesto'] ?? ''}',
      nombres: '${j['nombres'] ?? ''}',
      apellidos: '${j['apellidos'] ?? ''}',
      email: '${j['email'] ?? ''}',
      telefono: '${j['telefono'] ?? ''}',
      tipoDocumento: '${j['tipo_documento'] ?? ''}',
      numeroDocumento: '${j['numero_documento'] ?? ''}',
      ciudad: j['ciudad'] as String?,
      fuente: j['fuente'] as String?,
      postuladoEn: _fecha(j['postulado_en']),
      cvNombre: '${j['cv_nombre'] ?? 'cv.pdf'}',
      cvTamanoBytes: (j['cv_tamano'] as num?)?.toInt(),
      consentimientoVersion: j['consentimiento_version'] as String?,
      respuestas: respuestas is List
          ? [
              for (final r in respuestas)
                RespuestaCandidato(
                  pregunta: '${(r as Map)['pregunta'] ?? ''}',
                  respuesta: '${r['respuesta'] ?? ''}',
                ),
            ]
          : const [],
      cv: cv is Map ? cvEstructurado(mapa(cv)) : null,
      evaluacion: evaluacion is Map ? evaluacionDesde(mapa(evaluacion)) : null,
      decision: DecisionGdh.desdeApi(j['decision'] as String?),
      comentarioDecision: j['comentario_decision'] as String?,
      decididoPor: j['decidido_por'] as String?,
      decididoEn: _fecha(j['decidido_en']),
    );
  }

  static Evaluacion evaluacionDesde(Map<String, dynamic> j) => Evaluacion(
        puntaje: (j['puntaje'] as num?)?.round() ?? 0,
        resumen: j['resumen'] as String?,
        rubricaVersion: j['rubrica_version'] as String?,
        modelo: j['modelo'] as String?,
        evaluadaEn: _fecha(j['evaluada_en']),
        alertas: _textos(j['alertas']),
        criterios: j['criterios'] is List
            ? [
                for (final c in j['criterios'] as List)
                  CriterioEvaluado(
                    requisito: '${(c as Map)['requisito'] ?? ''}',
                    tipo: TipoCriterio.desdeApi(c['tipo'] as String?),
                    resultado: ResultadoCriterio.desdeApi(c['resultado'] as String?),
                    puntos: (c['puntos'] as num?)?.toDouble() ?? 0,
                    peso: (c['peso'] as num?)?.toDouble() ?? 0,
                    explicacion: '${c['explicacion'] ?? ''}',
                    evidencia: c['evidencia'] as String?,
                  ),
              ]
            : const [],
      );

  static CvEstructurado cvEstructurado(Map<String, dynamic> j) => CvEstructurado(
        experiencia: j['experiencia'] is List
            ? [
                for (final e in j['experiencia'] as List)
                  ExperienciaLaboral(
                    cargo: '${(e as Map)['cargo'] ?? ''}',
                    empresa: '${e['empresa'] ?? ''}',
                    periodo: e['periodo'] as String?,
                    descripcion: e['descripcion'] as String?,
                  ),
              ]
            : const [],
        formacion: j['formacion'] is List
            ? [
                for (final f in j['formacion'] as List)
                  Formacion(
                    titulo: '${(f as Map)['titulo'] ?? ''}',
                    institucion: '${f['institucion'] ?? ''}',
                    periodo: f['periodo'] as String?,
                  ),
              ]
            : const [],
        conocimientos: _textos(j['conocimientos']),
        idiomas: _textos(j['idiomas']),
      );

  static Map<String, dynamic> mapa(Object? v) {
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return Map<String, dynamic>.from(v);
    throw const FormatException('Se esperaba un objeto JSON');
  }

  static List<String> _textos(Object? v) => v is List ? [for (final e in v) '$e'] : const [];

  static DateTime? _fecha(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
}
