import 'oferta_publica.dart';
import 'postulacion.dart';

// S7-3 · Reglas que se revisan en pantalla, paso por paso, antes de enviar.
// El backend (S7-2, Diego) vuelve a validar todo: esto solo evita viajes inútiles
// y muestra el error junto al campo.

class CampoPostulante {
  CampoPostulante._();

  static const nombres = 'nombres';
  static const apellidos = 'apellidos';
  static const documento = 'documento';
  static const email = 'email';
  static const telefono = 'telefono';
  static const cv = 'cv';
  static const consentimiento = 'consentimiento';

  /// Clave del error de una pregunta.
  static String pregunta(String id) => 'pregunta:$id';
}

const int maxBytesCv = 5 * 1024 * 1024;
const List<String> extensionesCv = ['pdf', 'docx'];

final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');
final _soloDigitos = RegExp(r'^\d+$');
final _alfanumerico = RegExp(r'^[A-Za-z0-9]+$');

/// Paso 1.
Map<String, String> validarDatos(DatosPostulante d) {
  final e = <String, String>{};
  if (d.nombres.trim().length < 2) e[CampoPostulante.nombres] = 'Escribe tus nombres.';
  if (d.apellidos.trim().length < 2) e[CampoPostulante.apellidos] = 'Escribe tus apellidos.';

  final doc = d.numeroDocumento.trim();
  if (doc.isEmpty) {
    e[CampoPostulante.documento] = 'Escribe tu número de documento.';
  } else if (d.tipoDocumento == TipoDocumento.dni) {
    if (doc.length != 8 || !_soloDigitos.hasMatch(doc)) {
      e[CampoPostulante.documento] = 'El DNI tiene 8 números.';
    }
  } else if (doc.length < 6 || doc.length > 12 || !_alfanumerico.hasMatch(doc)) {
    e[CampoPostulante.documento] = 'Entre 6 y 12 letras o números, sin espacios.';
  }

  final email = d.email.trim();
  if (email.isEmpty) {
    e[CampoPostulante.email] = 'Escribe tu correo: ahí te llega el código de seguimiento.';
  } else if (!_email.hasMatch(email)) {
    e[CampoPostulante.email] = 'Revisa el correo (ejemplo: nombre@correo.com).';
  }

  final telefono = d.telefono.replaceAll(RegExp(r'[\s-]'), '');
  if (telefono.isEmpty) {
    e[CampoPostulante.telefono] = 'Escribe un celular para contactarte.';
  } else if (!RegExp(r'^\+?\d{9,15}$').hasMatch(telefono)) {
    e[CampoPostulante.telefono] = 'Revisa el número (9 dígitos, por ejemplo 987654321).';
  }
  return e;
}

/// Tipo real del archivo según sus primeros bytes (no basta con la extensión).
enum FormatoCv { pdf, docx, desconocido }

FormatoCv formatoReal(List<int> bytes) {
  bool empieza(List<int> firma) =>
      bytes.length >= firma.length &&
      List.generate(firma.length, (i) => bytes[i] == firma[i]).every((ok) => ok);
  if (empieza(const [0x25, 0x50, 0x44, 0x46])) return FormatoCv.pdf; // %PDF
  if (empieza(const [0x50, 0x4B, 0x03, 0x04])) return FormatoCv.docx; // ZIP (DOCX)
  return FormatoCv.desconocido;
}

/// Paso 2. Devuelve el mensaje de error o null si el CV sirve.
String? validarCv(ArchivoCv? cv) {
  if (cv == null) return 'Sube tu CV en PDF o Word (.docx).';
  if (!extensionesCv.contains(cv.extension)) {
    return 'Solo se aceptan archivos PDF o Word (.docx).';
  }
  if (cv.tamano == 0) return 'El archivo está vacío.';
  if (cv.tamano > maxBytesCv) {
    return 'El archivo pesa ${cv.tamanoLegible}. El máximo es 5 MB.';
  }
  final real = formatoReal(cv.bytes);
  final esperado = cv.extension == 'pdf' ? FormatoCv.pdf : FormatoCv.docx;
  if (real != esperado) {
    return 'El archivo no es un ${cv.extension.toUpperCase()} válido. Vuelve a exportarlo y súbelo otra vez.';
  }
  return null;
}

/// Paso 3.
Map<String, String> validarRespuestas(
  List<PreguntaPostulacion> preguntas,
  Map<String, String> respuestas,
) {
  final e = <String, String>{};
  for (final p in preguntas) {
    final r = (respuestas[p.id] ?? '').trim();
    if (p.obligatoria && r.isEmpty) {
      e[CampoPostulante.pregunta(p.id)] =
          p.tipo == TipoPregunta.textoCorto || p.tipo == TipoPregunta.textoLargo
              ? 'Responde esta pregunta.'
              : 'Elige una opción.';
    } else if (r.length > (p.tipo == TipoPregunta.textoLargo ? 1000 : 200)) {
      e[CampoPostulante.pregunta(p.id)] = 'Tu respuesta es muy larga.';
    }
  }
  return e;
}

/// Paso 4: sin consentimiento no se puede postular.
String? validarConsentimiento(bool aceptado) =>
    aceptado ? null : 'Para postular debes aceptar el tratamiento de tus datos.';
