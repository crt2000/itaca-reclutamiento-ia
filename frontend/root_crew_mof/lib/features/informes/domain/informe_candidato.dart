// S9-4 · Vista del informe por candidato (Dayana).
// El informe lo arma el backend (S9-1) con datos ya calculados: el puntaje y
// el desglose por requisito (S8-2). El gerente lo usa para preparar la entrevista.

import '../../candidatos/domain/candidato.dart';

/// Qué tanto se parece el candidato al perfil del puesto.
enum NivelCorrespondencia {
  alto('alto', 'Alta correspondencia', 'Encaja muy bien con el perfil.'),
  medio('medio', 'Correspondencia media', 'Encaja con el perfil, con puntos por confirmar.'),
  bajo('bajo', 'Baja correspondencia', 'Le faltan requisitos importantes del perfil.');

  const NivelCorrespondencia(this.valorApi, this.etiqueta, this.descripcion);

  final String valorApi;
  final String etiqueta;
  final String descripcion;

  static NivelCorrespondencia desdeApi(String? v) => NivelCorrespondencia.values
      .firstWhere((n) => n.valorApi == v, orElse: () => NivelCorrespondencia.bajo);
}

/// Algo que el candidato demuestra bien, con la evidencia del CV o de sus respuestas.
class Fortaleza {
  const Fortaleza({required this.titulo, required this.detalle, this.evidencia});

  final String titulo;
  final String detalle;
  final String? evidencia;
}

/// Un punto a confirmar en la entrevista, con el motivo y una pregunta sugerida.
class AspectoAExplorar {
  const AspectoAExplorar({
    required this.tema,
    required this.motivo,
    required this.preguntaSugerida,
  });

  final String tema;
  final String motivo;
  final String preguntaSugerida;
}

class InformeCandidato {
  const InformeCandidato({
    required this.candidatoId,
    required this.codigo,
    required this.nombreCompleto,
    required this.puesto,
    required this.nivel,
    required this.puntaje,
    required this.cumplimiento,
    required this.fortalezas,
    required this.aspectosAExplorar,
    required this.generadoEn,
    this.resumen,
    this.alertas = const [],
    this.decision = DecisionGdh.pendiente,
    this.rubricaVersion,
    this.modelo,
  });

  final String candidatoId;
  final String codigo;
  final String nombreCompleto;
  final String puesto;
  final NivelCorrespondencia nivel;

  /// 0 a 100, el mismo del detalle del candidato (S8-4).
  final int puntaje;

  /// Cumplimiento del perfil: cada requisito con su resultado.
  final List<CriterioEvaluado> cumplimiento;
  final List<Fortaleza> fortalezas;
  final List<AspectoAExplorar> aspectosAExplorar;
  final DateTime generadoEn;
  final String? resumen;
  final List<String> alertas;
  final DecisionGdh decision;
  final String? rubricaVersion;
  final String? modelo;

  List<CriterioEvaluado> get minimos =>
      cumplimiento.where((c) => c.tipo == TipoCriterio.minimo).toList();

  List<CriterioEvaluado> get deseables =>
      cumplimiento.where((c) => c.tipo == TipoCriterio.deseable).toList();

  int get minimosCumplidos => minimos.where((c) => c.resultado == ResultadoCriterio.cumple).length;

  double get puntosDeseables => deseables.fold(0, (s, c) => s + c.puntos);

  double get pesoDeseables => deseables.fold(0, (s, c) => s + c.peso);

  /// "Informe_Quispe_POST-2026-0011.pdf"
  String get nombreArchivoPdf {
    final partes = nombreCompleto.trim().split(RegExp(r'\s+'));
    final apellido = partes.length >= 3 ? partes[partes.length - 2] : partes.last;
    final limpio = _sinTildes(apellido).replaceAll(RegExp(r'[^A-Za-z0-9-]'), '');
    return 'Informe_${limpio}_$codigo.pdf';
  }
}

String _sinTildes(String s) {
  const de = 'áéíóúÁÉÍÓÚñÑüÜ';
  const a = 'aeiouAEIOUnNuU';
  final b = StringBuffer();
  for (final r in s.split('')) {
    final i = de.indexOf(r);
    b.write(i < 0 ? r : a[i]);
  }
  return b.toString();
}
