import '../../candidatos/domain/candidato.dart';
import 'informe_candidato.dart';

/// Arma el informe a partir de datos **ya calculados** (la evaluación de S8-2),
/// sin volver a llamar a la IA. Es la misma regla que se propone a S9-1 en
/// docs/informes/CONTRATO_API_INFORMES.md; la app la usa con datos de ejemplo.
///
/// Función pura: mismo candidato → mismo informe (fácil de probar).
class ArmadorInforme {
  const ArmadorInforme._();

  /// Umbrales del nivel de correspondencia (propuesta; S9-1 decide los finales).
  static const umbralAlto = 80;
  static const umbralMedio = 60;

  /// null si el candidato todavía no tiene evaluación.
  static InformeCandidato? desde(Candidato c, {required DateTime ahora}) {
    final e = c.evaluacion;
    if (e == null) return null;
    return InformeCandidato(
      candidatoId: c.id,
      codigo: c.codigo,
      nombreCompleto: c.nombreCompleto,
      puesto: c.puesto,
      nivel: nivel(puntaje: e.puntaje, cumpleMinimos: e.cumpleMinimos),
      puntaje: e.puntaje,
      resumen: e.resumen,
      cumplimiento: e.criterios,
      fortalezas: [
        for (final k in e.criterios)
          if (k.resultado == ResultadoCriterio.cumple)
            Fortaleza(titulo: k.requisito, detalle: k.explicacion, evidencia: k.evidencia),
      ],
      aspectosAExplorar: [
        // Primero los mínimos: son los que pueden cambiar la decisión.
        for (final k in [...e.minimos, ...e.deseables])
          if (k.resultado != ResultadoCriterio.cumple)
            AspectoAExplorar(tema: k.requisito, motivo: k.explicacion, preguntaSugerida: pregunta(k)),
      ],
      alertas: e.alertas,
      decision: c.decision,
      rubricaVersion: e.rubricaVersion,
      modelo: e.modelo,
      generadoEn: ahora,
    );
  }

  /// Si no cumple un mínimo, la correspondencia es baja aunque sume puntos.
  static NivelCorrespondencia nivel({required int puntaje, required bool cumpleMinimos}) {
    if (!cumpleMinimos) return NivelCorrespondencia.bajo;
    if (puntaje >= umbralAlto) return NivelCorrespondencia.alto;
    if (puntaje >= umbralMedio) return NivelCorrespondencia.medio;
    return NivelCorrespondencia.bajo;
  }

  /// Pregunta abierta para la entrevista según lo que faltó.
  static String pregunta(CriterioEvaluado k) => switch (k.resultado) {
        ResultadoCriterio.noCumple when k.tipo == TipoCriterio.minimo =>
          'El puesto pide "${k.requisito}". ¿Qué formación o experiencia equivalente '
              'tienes que podamos considerar?',
        ResultadoCriterio.noCumple =>
          '¿Has trabajado en algo relacionado con "${k.requisito}"? Cuéntanos cómo.',
        ResultadoCriterio.parcial =>
          'Cuéntanos un caso concreto en el que aplicaste "${k.requisito}" y qué resultado obtuviste.',
        ResultadoCriterio.sinEvidencia =>
          'Tu CV no menciona "${k.requisito}". ¿Tienes experiencia con esto?',
        ResultadoCriterio.cumple => '',
      };
}
