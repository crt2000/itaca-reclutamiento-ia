import 'dart:typed_data';

// S7-3 · Lo que el postulante envía y lo que recibe al terminar.

enum TipoDocumento {
  dni('dni', 'DNI', 8),
  carneExtranjeria('ce', 'Carné de extranjería', 12),
  pasaporte('pasaporte', 'Pasaporte', 12);

  const TipoDocumento(this.valorApi, this.etiqueta, this.largoMaximo);

  final String valorApi;
  final String etiqueta;
  final int largoMaximo;
}

/// Paso 1: datos personales.
class DatosPostulante {
  const DatosPostulante({
    this.nombres = '',
    this.apellidos = '',
    this.tipoDocumento = TipoDocumento.dni,
    this.numeroDocumento = '',
    this.email = '',
    this.telefono = '',
    this.ciudad = '',
  });

  final String nombres;
  final String apellidos;
  final TipoDocumento tipoDocumento;
  final String numeroDocumento;
  final String email;
  final String telefono;
  final String ciudad;

  DatosPostulante copyWith({
    String? nombres,
    String? apellidos,
    TipoDocumento? tipoDocumento,
    String? numeroDocumento,
    String? email,
    String? telefono,
    String? ciudad,
  }) =>
      DatosPostulante(
        nombres: nombres ?? this.nombres,
        apellidos: apellidos ?? this.apellidos,
        tipoDocumento: tipoDocumento ?? this.tipoDocumento,
        numeroDocumento: numeroDocumento ?? this.numeroDocumento,
        email: email ?? this.email,
        telefono: telefono ?? this.telefono,
        ciudad: ciudad ?? this.ciudad,
      );
}

/// Paso 2: el CV ya leído en memoria.
class ArchivoCv {
  const ArchivoCv({required this.nombre, required this.bytes});

  final String nombre;
  final Uint8List bytes;

  int get tamano => bytes.length;

  String get extension {
    final punto = nombre.lastIndexOf('.');
    return punto < 0 ? '' : nombre.substring(punto + 1).toLowerCase();
  }

  /// "1,2 MB" / "350 KB"
  String get tamanoLegible {
    if (tamano >= 1024 * 1024) {
      return '${(tamano / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',')} MB';
    }
    return '${(tamano / 1024).ceil()} KB';
  }

  String get mimeType => extension == 'pdf'
      ? 'application/pdf'
      : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
}

/// Todo lo que se envía al final.
class NuevaPostulacion {
  const NuevaPostulacion({
    required this.ofertaId,
    required this.datos,
    required this.cv,
    required this.respuestas,
    required this.consentimientoAceptado,
    required this.consentimientoVersion,
    this.fuente,
  });

  final String ofertaId;
  final DatosPostulante datos;
  final ArchivoCv cv;

  /// id de la pregunta -> respuesta ("si"/"no" en las de sí/no).
  final Map<String, String> respuestas;
  final bool consentimientoAceptado;
  final String consentimientoVersion;

  /// De dónde llegó (?f=linkedin, ?f=facebook...). Lo usa S7-1 para medir fuentes.
  final String? fuente;
}

/// Respuesta del servidor: el código con el que el postulante sigue su proceso (S7-4, Edu).
class ConfirmacionPostulacion {
  const ConfirmacionPostulacion({
    required this.codigo,
    required this.puesto,
    required this.empresa,
    required this.recibidaEn,
    this.email,
  });

  final String codigo;
  final String puesto;
  final String empresa;
  final DateTime recibidaEn;

  /// Correo al que se envió la confirmación (si el backend lo informa).
  final String? email;
}
