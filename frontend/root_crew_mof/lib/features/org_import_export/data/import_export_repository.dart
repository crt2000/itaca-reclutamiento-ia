import 'dart:typed_data';

import '../../../core/network/api_cliente.dart';
import '../../../core/utils/json_lectura.dart';
import '../domain/lote_importacion.dart';

/// Importación/exportación del organigrama (backend de Dandy, `router_importacion.py`).
class ImportExportRepository {
  ImportExportRepository(this._api);

  final ApiCliente _api;

  /// Formatos aceptados por el backend.
  static const extensiones = ['xlsx', 'csv'];

  /// GET /org/importacion/plantilla?formato=xlsx|csv
  Future<Uint8List> descargarPlantilla(String formato) =>
      _api.descargar(Rutas.plantilla, query: {'formato': formato});

  /// POST /org/importacion/vista-previa (multipart, campo "archivo"). No guarda nada.
  Future<LoteImportacion> vistaPrevia({required String nombre, required Uint8List bytes}) async {
    final r = await _api.subirArchivo(Rutas.vistaPrevia, nombreArchivo: nombre, bytes: bytes);
    return lote(JsonLectura.mapa(r));
  }

  /// POST /org/importacion/{id}/confirmar. Todo o nada: 422 si hay errores.
  Future<LoteImportacion> confirmar(String loteId) async {
    final r = await _api.post(Rutas.confirmarLote(loteId));
    return lote(JsonLectura.mapa(r));
  }

  /// GET /org/exportacion?formato=xlsx|csv
  Future<Uint8List> exportar(String formato) =>
      _api.descargar(Rutas.exportacion, query: {'formato': formato});

  static LoteImportacion lote(Map<String, dynamic> j) {
    final res = JsonLectura.mapa(j['resumen']);
    return LoteImportacion(
      id: JsonLectura.texto(j['id']),
      archivoNombre: JsonLectura.texto(j['archivo_nombre']),
      formato: JsonLectura.texto(j['formato']),
      estado: EstadoLote.desdeApi(j['estado'] as String?),
      resumen: ResumenLote(
        totalFilas: JsonLectura.entero(res['total_filas']),
        filasValidas: JsonLectura.entero(res['filas_validas']),
        filasConErrores: JsonLectura.entero(res['filas_con_errores']),
        totalErrores: JsonLectura.entero(res['total_errores']),
        areasACrear: [
          for (final a in (res['areas_a_crear'] as List? ?? const [])) '$a',
        ],
        puestosACrear: JsonLectura.entero(res['puestos_a_crear']),
        puestosAActualizar: JsonLectura.entero(res['puestos_a_actualizar']),
      ),
      errores: [
        for (final e in JsonLectura.lista(j['errores']))
          ErrorFila(
            fila: JsonLectura.entero(e['fila']),
            columna: JsonLectura.texto(e['columna']),
            motivo: JsonLectura.texto(e['motivo']),
          ),
      ],
      filas: [
        for (final f in JsonLectura.lista(j['filas']))
          FilaImportada(
            fila: JsonLectura.entero(f['fila']),
            valido: f['valido'] as bool? ?? true,
            accion: JsonLectura.textoONulo(f['accion']),
            datos: {
              for (final e in JsonLectura.mapa(f['datos']).entries)
                e.key: JsonLectura.texto(e.value),
            },
          ),
      ],
      creadoEn: JsonLectura.fecha(j['created_at']),
      confirmadoEn: JsonLectura.fecha(j['confirmado_at']),
    );
  }
}
