import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// Archivo elegido por el usuario, ya leído en memoria.
class ArchivoElegido {
  const ArchivoElegido({required this.nombre, required this.bytes});

  final String nombre;
  final Uint8List bytes;

  String get extension {
    final punto = nombre.lastIndexOf('.');
    return punto < 0 ? '' : nombre.substring(punto + 1).toLowerCase();
  }
}

/// Abrir y guardar archivos (Web, escritorio y móvil).
/// Es una interfaz para poder reemplazarla en las pruebas.
abstract interface class ServicioArchivos {
  /// Abre el explorador de archivos. Devuelve null si el usuario cancela.
  Future<ArchivoElegido?> elegir({required List<String> extensiones});

  /// En Web descarga el archivo; en escritorio y móvil abre "Guardar como".
  /// Devuelve false si el usuario cancela.
  Future<bool> guardar({
    required String nombre,
    required Uint8List bytes,
    required String mimeType,
  });
}

class ServicioArchivosFilePicker implements ServicioArchivos {
  const ServicioArchivosFilePicker();

  @override
  Future<ArchivoElegido?> elegir({required List<String> extensiones}) async {
    final archivo = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: extensiones,
    );
    if (archivo == null) return null;
    return ArchivoElegido(nombre: archivo.name, bytes: await archivo.readAsBytes());
  }

  @override
  Future<bool> guardar({
    required String nombre,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    final uri = await FilePicker.saveFile(
      fileName: nombre,
      bytes: bytes,
      mimeType: mimeType,
    );
    return uri != null;
  }
}

class TiposMime {
  TiposMime._();

  static const xlsx = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
  static const csv = 'text/csv';

  static String de(String formato) => formato == 'csv' ? csv : xlsx;
}
