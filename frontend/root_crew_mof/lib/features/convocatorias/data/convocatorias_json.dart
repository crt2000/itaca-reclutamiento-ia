import '../../../core/utils/json_lectura.dart';
import '../domain/convocatoria.dart';

/// JSON <-> entidades. Contrato: docs/convocatorias/CONTRATO_API_CONVOCATORIAS.md.
/// Si el backend cambia un campo, se ajusta solo aquí.
class ConvocatoriasJson {
  ConvocatoriasJson._();

  static Convocatoria convocatoria(Map<String, dynamic> j) {
    int? entero(Object? v) => v is num ? v.toInt() : null;
    return Convocatoria(
      id: JsonLectura.texto(j['id']),
      requerimientoId: JsonLectura.texto(j['requerimiento_id']),
      puestoNombre: JsonLectura.texto(j['puesto_nombre']),
      estado: EstadoConvocatoria.desdeApi(j['estado'] as String?),
      titulo: JsonLectura.texto(j['titulo']),
      textoRedes: JsonLectura.texto(j['texto_redes']),
      textoBolsa: JsonLectura.texto(j['texto_bolsa']),
      cantidad: JsonLectura.entero(j['cantidad'], porDefecto: 1),
      fechaRequerida: JsonLectura.fecha(j['fecha_requerida']),
      perfilVersion: entero(j['perfil_version']),
      perfilActualVersion: entero(j['perfil_actual_version']),
      perfilDesactualizado: j['perfil_desactualizado'] == true,
      generador: JsonLectura.textoONulo(j['generador']),
      editado: j['editado'] == true,
      comentarioRevision: JsonLectura.textoONulo(j['comentario_revision']),
      publicadaEn: JsonLectura.fecha(j['publicado_en']),
      creada: JsonLectura.fecha(j['created_at']),
      actualizada: JsonLectura.fecha(j['updated_at']),
    );
  }

  /// Cuerpo de PATCH: solo los campos que cambiaron (el backend no acepta nulos).
  static Map<String, dynamic> editar({
    String? titulo,
    String? textoRedes,
    String? textoBolsa,
  }) =>
      {
        if (titulo != null) 'titulo': titulo,
        if (textoRedes != null) 'texto_redes': textoRedes,
        if (textoBolsa != null) 'texto_bolsa': textoBolsa,
      };

  static Map<String, dynamic> devolver(String comentario) =>
      {'comentario_revision': comentario.trim()};

  /// Cuerpo de POST /publicar: solo hace falta si el perfil cambió.
  static Map<String, dynamic>? publicar({required bool perfilRevisado}) =>
      perfilRevisado ? {'perfil_revisado': true} : null;
}
