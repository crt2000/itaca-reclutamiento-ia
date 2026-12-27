import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/utils/fechas.dart';
import '../../candidatos/domain/candidato.dart';
import '../domain/informe_candidato.dart';

/// Genera el PDF del informe (A4, una o más páginas) con las mismas secciones
/// que la pantalla. Lo usa el modo de ejemplo; con el backend, el PDF lo genera
/// el servidor (S9-1) y la app solo lo descarga.
class PdfInforme {
  const PdfInforme._();

  static const _primario = PdfColor.fromInt(0xFF4A5A8C);
  static const _gris = PdfColor.fromInt(0xFF5F6368);
  static const _borde = PdfColor.fromInt(0xFFD0D4DC);
  static const _fondo = PdfColor.fromInt(0xFFF1F3F8);

  static Future<Uint8List> generar(InformeCandidato i, {bool comprimir = true}) {
    final doc = pw.Document(
      compress: comprimir,
      title: _t('Informe del candidato - ${i.nombreCompleto}'),
      author: 'HUB Itaca',
      creator: 'HUB Itaca',
      subject: _t(i.puesto),
    );
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(44, 40, 44, 48),
        header: (ctx) => ctx.pageNumber == 1
            ? pw.SizedBox()
            : pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 12),
                child: _texto('${i.nombreCompleto} · ${i.puesto} · ${i.codigo}', tamano: 8, color: _gris),
              ),
        footer: (ctx) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            _texto('HUB Ítaca · Informe de apoyo para la entrevista', tamano: 8, color: _gris),
            _texto('Página ${ctx.pageNumber} de ${ctx.pagesCount}', tamano: 8, color: _gris),
          ],
        ),
        build: (ctx) => [
          _encabezado(i),
          pw.SizedBox(height: 14),
          if (i.resumen != null && i.resumen!.trim().isNotEmpty) ...[
            _titulo('Resumen'),
            _texto(i.resumen!),
            pw.SizedBox(height: 12),
          ],
          _titulo('Cumplimiento del perfil'),
          _texto(
            'Requisitos mínimos: ${i.minimosCumplidos} de ${i.minimos.length} cumplidos · '
            'Deseables: ${_n(i.puntosDeseables)} de ${_n(i.pesoDeseables)} pts',
            tamano: 9,
            color: _gris,
          ),
          pw.SizedBox(height: 6),
          _tabla(i.cumplimiento),
          pw.SizedBox(height: 14),
          _titulo('Fortalezas'),
          if (i.fortalezas.isEmpty) _texto('No se identificaron fortalezas claras en el CV.'),
          for (final f in i.fortalezas) _punto(f.titulo, f.detalle, extra: f.evidencia, comillas: true),
          pw.SizedBox(height: 10),
          _titulo('Aspectos a explorar en la entrevista'),
          if (i.aspectosAExplorar.isEmpty) _texto('Nada pendiente: el CV sustenta todos los requisitos.'),
          for (final a in i.aspectosAExplorar)
            _punto(a.tema, a.motivo, extra: 'Pregunta sugerida: ${a.preguntaSugerida}'),
          if (i.alertas.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            _titulo('Alertas'),
            for (final a in i.alertas) _punto('Atención', a),
          ],
          pw.SizedBox(height: 16),
          pw.Divider(color: _borde),
          _texto(
            'Informe generado el ${formatearFechaHora(i.generadoEn)} a partir de la evaluación asistida'
            '${_trazabilidad(i)}. '
            'La IA ordena y explica; la decisión es de GDH y del gerente. '
            'Contiene datos personales: úsalo solo para este proceso de selección (Ley N.º 29733).',
            tamano: 8,
            color: _gris,
          ),
        ],
      ),
    );
    return doc.save();
  }

  static pw.Widget _encabezado(InformeCandidato i) {
    final color = switch (i.nivel) {
      NivelCorrespondencia.alto => PdfColors.green800,
      NivelCorrespondencia.medio => PdfColors.amber900,
      NivelCorrespondencia.bajo => PdfColors.red800,
    };
    return pw.Container(
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: _fondo,
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _texto('INFORME DEL CANDIDATO', tamano: 8, color: _primario, negrita: true),
                pw.SizedBox(height: 4),
                _texto(i.nombreCompleto, tamano: 18, negrita: true),
                pw.SizedBox(height: 2),
                _texto('${i.puesto} · Código ${i.codigo}', tamano: 10, color: _gris),
                pw.SizedBox(height: 2),
                _texto('Decisión de GDH: ${i.decision.etiqueta}', tamano: 10, color: _gris),
              ],
            ),
          ),
          pw.SizedBox(width: 12),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              _texto('${i.puntaje} / 100', tamano: 20, negrita: true, color: _primario),
              pw.SizedBox(height: 4),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: color),
                  borderRadius: pw.BorderRadius.circular(10),
                ),
                child: _texto(i.nivel.etiqueta, tamano: 9, negrita: true, color: color),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _tabla(List<CriterioEvaluado> criterios) {
    pw.Widget celda(String t, {bool cabecera = false, PdfColor? color}) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          child: _texto(t, tamano: 9, negrita: cabecera, color: color),
        );
    return pw.Table(
      border: pw.TableBorder.all(color: _borde, width: 0.6),
      columnWidths: const {
        0: pw.FlexColumnWidth(4.2),
        1: pw.FlexColumnWidth(1.3),
        2: pw.FlexColumnWidth(1.7),
        3: pw.FlexColumnWidth(1.2),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: _fondo),
          children: [
            celda('Requisito', cabecera: true),
            celda('Tipo', cabecera: true),
            celda('Resultado', cabecera: true),
            celda('Puntos', cabecera: true),
          ],
        ),
        for (final c in criterios)
          pw.TableRow(
            children: [
              celda(c.requisito),
              celda(c.tipo == TipoCriterio.minimo ? 'Mínimo' : 'Deseable'),
              celda(
                c.resultado.etiqueta,
                color: switch (c.resultado) {
                  ResultadoCriterio.cumple => PdfColors.green800,
                  ResultadoCriterio.parcial => PdfColors.amber900,
                  ResultadoCriterio.noCumple => PdfColors.red800,
                  ResultadoCriterio.sinEvidencia => _gris,
                },
              ),
              celda('${_n(c.puntos)} / ${_n(c.peso)}'),
            ],
          ),
      ],
    );
  }

  static pw.Widget _titulo(String t) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 5),
        child: _texto(t, tamano: 12, negrita: true, color: _primario),
      );

  static pw.Widget _punto(String titulo, String detalle, {String? extra, bool comillas = false}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 7, left: 2),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 1, right: 6),
              child: _texto('-', tamano: 10, color: _primario, negrita: true),
            ),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  _texto(titulo, negrita: true),
                  _texto(detalle),
                  if (extra != null && extra.trim().isNotEmpty)
                    _texto(comillas ? 'Evidencia: $extra' : extra, tamano: 9, color: _gris, cursiva: true),
                ],
              ),
            ),
          ],
        ),
      );

  static pw.Widget _texto(
    String t, {
    double tamano = 10,
    bool negrita = false,
    bool cursiva = false,
    PdfColor? color,
  }) =>
      pw.Text(
        _t(t),
        style: pw.TextStyle(
          fontSize: tamano,
          fontWeight: negrita ? pw.FontWeight.bold : pw.FontWeight.normal,
          fontStyle: cursiva ? pw.FontStyle.italic : pw.FontStyle.normal,
          color: color ?? PdfColors.black,
          lineSpacing: 1.5,
        ),
      );

  /// ". Rúbrica X · modelo Y" o "" si no hay datos.
  static String _trazabilidad(InformeCandidato i) {
    final partes = [
      if (i.rubricaVersion != null) 'Rúbrica ${i.rubricaVersion}',
      if (i.modelo != null) 'modelo ${i.modelo}',
    ];
    return partes.isEmpty ? '' : '. ${partes.join(' · ')}';
  }

  static String _n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  /// Las fuentes estándar del PDF solo traen Latin-1 (tildes y ñ sí; rayas y
  /// comillas tipográficas no): se cambian por equivalentes para que nada falle.
  static String _t(String s) {
    const reemplazos = {
      '–': '-', '—': '-', '‒': '-', '“': '"', '”': '"', '„': '"', '‘': "'", '’': "'",
      '…': '...', '•': '-', '→': '->', '≥': '>=', '≤': '<=', '\u00A0': ' ',
    };
    final b = StringBuffer();
    for (final r in s.runes) {
      final ch = String.fromCharCode(r);
      final reemplazo = reemplazos[ch];
      if (reemplazo != null) {
        b.write(reemplazo);
      } else if (r <= 0xFF) {
        b.write(ch);
      } else {
        b.write('?');
      }
    }
    return b.toString();
  }
}
