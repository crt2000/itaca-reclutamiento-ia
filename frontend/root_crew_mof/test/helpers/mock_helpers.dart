import 'dart:io';
import 'dart:typed_data';

import 'package:root_crew_mof/app/entorno.dart';
import 'package:root_crew_mof/core/config/app_config.dart';
import 'package:root_crew_mof/core/files/servicio_archivos.dart';
import 'package:root_crew_mof/mock_backend/mock_servidor.dart';

/// Lee los assets desde el disco de forma síncrona (funciona también dentro
/// de testWidgets, donde la E/S asíncrona real no avanza).
Future<String> leerTexto(String ruta) async => File(ruta).readAsStringSync();

Future<Uint8List> leerBytes(String ruta) async => File(ruta).readAsBytesSync();

MockServidor servidorDePrueba({
  Duration duracionToken = const Duration(minutes: 15),
  Duration duracionSesion = const Duration(hours: 8),
  DateTime Function()? reloj,
}) =>
    MockServidor(
      cargarTexto: leerTexto,
      cargarBytes: leerBytes,
      latencia: Duration.zero,
      duracionToken: duracionToken,
      duracionSesion: duracionSesion,
      // Fecha fija: las licencias de ejemplo tienen fechas reales y las
      // pruebas no deben depender del día en que se ejecutan.
      reloj: reloj ?? () => fechaDePrueba,
    );

final fechaDePrueba = DateTime(2026, 12, 4, 10);

Entorno entornoDePrueba({MockServidor? servidor, ServicioArchivos? archivos}) => Entorno(
      config: const AppConfig(usarMock: true, apiBaseUrl: 'http://localhost:8000', tenantId: ''),
      servidor: servidor ?? servidorDePrueba(),
      archivos: archivos ?? ArchivosFalsos(),
      cargarTexto: leerTexto,
    );

/// Selector de archivos falso: devuelve [elegido] y guarda lo descargado.
class ArchivosFalsos implements ServicioArchivos {
  ArchivosFalsos({this.elegido});

  ArchivoElegido? elegido;
  final List<String> guardados = [];

  @override
  Future<ArchivoElegido?> elegir({required List<String> extensiones}) async => elegido;

  @override
  Future<bool> guardar({
    required String nombre,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    guardados.add(nombre);
    return true;
  }
}

const passwordDemo = 'Itaca.Demo2026';
const empresaA = '11111111-1111-1111-1111-111111111111';
const empresaB = '22222222-2222-2222-2222-222222222222';
