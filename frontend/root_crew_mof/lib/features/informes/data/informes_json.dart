import '../../candidatos/data/candidatos_json.dart';
import '../../candidatos/domain/candidato.dart';
import '../domain/informe_candidato.dart';

/// Rutas y lectura del JSON del informe (contrato en docs/informes/).
class InformesJson {
  const InformesJson._();

  static String informe(String candidatoId) => '/api/v1/candidatos/$candidatoId/informe';
  static String pdf(String candidatoId) => '/api/v1/candidatos/$candidatoId/informe.pdf';

  static InformeCandidato informeDesde(Map<String, dynamic> j) => InformeCandidato(
        candidatoId: '${j['candidato_id'] ?? ''}',
        codigo: '${j['codigo'] ?? ''}',
        nombreCompleto: '${j['nombre_completo'] ?? ''}',
        puesto: '${j['puesto'] ?? ''}',
        nivel: NivelCorrespondencia.desdeApi(j['nivel'] as String?),
        puntaje: (j['puntaje'] as num?)?.round() ?? 0,
        resumen: j['resumen'] as String?,
        // Cada requisito tiene la misma forma que en el detalle del candidato.
        cumplimiento: CandidatosJson.evaluacionDesde({'criterios': j['cumplimiento']}).criterios,
        fortalezas: [
          for (final f in _lista(j['fortalezas']))
            Fortaleza(
              titulo: '${f['titulo'] ?? ''}',
              detalle: '${f['detalle'] ?? ''}',
              evidencia: f['evidencia'] as String?,
            ),
        ],
        aspectosAExplorar: [
          for (final a in _lista(j['aspectos_a_explorar']))
            AspectoAExplorar(
              tema: '${a['tema'] ?? ''}',
              motivo: '${a['motivo'] ?? ''}',
              preguntaSugerida: '${a['pregunta_sugerida'] ?? ''}',
            ),
        ],
        alertas: [for (final a in (j['alertas'] as List?) ?? const []) '$a'],
        decision: DecisionGdh.desdeApi(j['decision'] as String?),
        rubricaVersion: j['rubrica_version'] as String?,
        modelo: j['modelo'] as String?,
        generadoEn: DateTime.tryParse('${j['generado_en']}')?.toLocal() ?? DateTime.now(),
      );

  static List<Map<String, dynamic>> _lista(Object? v) =>
      v is List ? [for (final e in v) if (e is Map) Map<String, dynamic>.from(e)] : const [];
}
