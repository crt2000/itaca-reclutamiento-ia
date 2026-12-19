import '../../../core/network/api_exception.dart';
import '../domain/convocatoria.dart';
import '../domain/convocatorias_repository.dart';

/// Convocatorias de ejemplo en memoria (mientras la API de Dandy no esté integrada).
/// Aplica las mismas reglas que el backend. Se pierden al cerrar la app.
class ConvocatoriasRepositoryMemoria implements ConvocatoriasRepository {
  ConvocatoriasRepositoryMemoria({
    bool conEjemplos = true,
    this.latencia = const Duration(milliseconds: 250),
    DateTime Function()? reloj,
  }) : _reloj = reloj ?? DateTime.now {
    if (conEjemplos) _agregarEjemplos();
  }

  final Duration latencia;
  final DateTime Function() _reloj;
  final List<Convocatoria> _items = [];

  @override
  Future<List<Convocatoria>> listar({EstadoConvocatoria? estado}) async {
    await _esperar();
    return [
      for (final c in _items)
        if (estado == null || c.estado == estado) c,
    ];
  }

  @override
  Future<Convocatoria> editar(
    String id, {
    String? titulo,
    String? textoRedes,
    String? textoBolsa,
  }) async {
    await _esperar();
    final c = _buscar(id);
    if (c.publicada) {
      throw const ApiException('Una convocatoria publicada ya no se puede editar.', codigo: 409);
    }
    if (titulo == null && textoRedes == null && textoBolsa == null) {
      throw const ApiException('Indica al menos un campo.', codigo: 422);
    }
    _validar('El título', titulo, LimitesConvocatoria.tituloMin, LimitesConvocatoria.tituloMax);
    _validar('El texto para redes', textoRedes, LimitesConvocatoria.redesMin,
        LimitesConvocatoria.redesMax);
    _validar('El texto para bolsa', textoBolsa, LimitesConvocatoria.bolsaMin,
        LimitesConvocatoria.bolsaMax);
    return _guardar(c.copyWith(
      titulo: titulo,
      textoRedes: textoRedes,
      textoBolsa: textoBolsa,
      editado: true,
      actualizada: _reloj(),
    ));
  }

  @override
  Future<Convocatoria> regenerar(String id) async {
    await _esperar();
    final c = _buscar(id);
    if (c.estado != EstadoConvocatoria.borrador) {
      throw const ApiException('Solo se pueden regenerar los textos de un borrador.', codigo: 409);
    }
    final t = _textos(c.puestoNombre, c.cantidad);
    return _guardar(Convocatoria(
      id: c.id,
      requerimientoId: c.requerimientoId,
      puestoNombre: c.puestoNombre,
      estado: c.estado,
      titulo: t.titulo,
      textoRedes: t.redes,
      textoBolsa: t.bolsa,
      cantidad: c.cantidad,
      fechaRequerida: c.fechaRequerida,
      perfilVersion: c.perfilVersion,
      perfilActualVersion: c.perfilActualVersion,
      perfilDesactualizado: c.perfilDesactualizado,
      generador: c.generador,
      editado: false,
      comentarioRevision: c.comentarioRevision,
      creada: c.creada,
      actualizada: _reloj(),
    ));
  }

  @override
  Future<Convocatoria> enviarRevision(String id) async {
    await _esperar();
    final c = _buscar(id);
    if (c.estado != EstadoConvocatoria.borrador) {
      throw const ApiException('Solo un borrador se puede enviar a revisión.', codigo: 409);
    }
    return _guardar(c.copyWith(
      estado: EstadoConvocatoria.enRevision,
      limpiarComentario: true,
      actualizada: _reloj(),
    ));
  }

  @override
  Future<Convocatoria> devolver(String id, {required String comentario}) async {
    await _esperar();
    final c = _buscar(id);
    if (c.estado != EstadoConvocatoria.enRevision) {
      throw const ApiException('Solo se devuelve una convocatoria en revisión.', codigo: 409);
    }
    if (comentario.trim().isEmpty) {
      throw const ApiException('El comentario es obligatorio al devolver.', codigo: 422);
    }
    return _guardar(c.copyWith(
      estado: EstadoConvocatoria.borrador,
      comentarioRevision: comentario.trim(),
      actualizada: _reloj(),
    ));
  }

  @override
  Future<Convocatoria> publicar(String id, {bool perfilRevisado = false}) async {
    await _esperar();
    final c = _buscar(id);
    if (c.estado != EstadoConvocatoria.enRevision) {
      throw const ApiException('Solo se publica una convocatoria en revisión.', codigo: 409);
    }
    if (c.perfilDesactualizado && !perfilRevisado) {
      throw const ApiException(
        'El perfil del puesto cambió. Revísalo y confirma antes de publicar.',
        codigo: 409,
      );
    }
    return _guardar(c.copyWith(
      estado: EstadoConvocatoria.publicada,
      publicadaEn: _reloj(),
      actualizada: _reloj(),
    ));
  }

  // ------------------------------------------------------------ Internos

  Future<void> _esperar() async {
    if (latencia > Duration.zero) await Future<void>.delayed(latencia);
  }

  Convocatoria _buscar(String id) {
    final i = _items.indexWhere((c) => c.id == id);
    if (i < 0) {
      throw const ApiException('La convocatoria no existe o es de otra empresa.', codigo: 404);
    }
    return _items[i];
  }

  Convocatoria _guardar(Convocatoria nueva) {
    final i = _items.indexWhere((c) => c.id == nueva.id);
    _items[i] = nueva;
    return nueva;
  }

  void _validar(String campo, String? valor, int min, int max) {
    if (valor == null) return;
    final n = valor.trim().length;
    if (n < min || n > max) {
      throw ApiException('$campo debe tener entre $min y $max caracteres.', codigo: 422);
    }
  }

  static ({String titulo, String redes, String bolsa}) _textos(String puesto, int cantidad) {
    final vacantes = cantidad == 1 ? '1 vacante' : '$cantidad vacantes';
    return (
      titulo: '$puesto – Grupo Ítaca',
      redes: '📢 ¡Grupo Ítaca (ejemplo) busca $puesto!\n\n'
          '✅ $vacantes disponibles.\n'
          '📩 Postula desde el enlace de esta publicación.\n\n'
          '#Empleo #Piura',
      bolsa: '$puesto – Grupo Ítaca\n\n'
          'Empresa: Grupo Ítaca (datos de ejemplo)\n'
          'Vacantes: $cantidad\n\n'
          'Funciones principales:\n'
          '- Función de ejemplo 1.\n'
          '- Función de ejemplo 2.\n\n'
          'Tus datos personales se tratarán según la Ley N.º 29733.',
    );
  }

  void _agregarEjemplos() {
    final hoy = _reloj();
    Convocatoria ej(
      String n,
      String puesto,
      EstadoConvocatoria estado, {
      int cantidad = 1,
      bool desactualizado = false,
      String? comentario,
      bool publicada = false,
    }) {
      final t = _textos(puesto, cantidad);
      return Convocatoria(
        id: 'c-00$n',
        requerimientoId: 'r-00$n',
        puestoNombre: puesto,
        estado: estado,
        titulo: t.titulo,
        textoRedes: t.redes,
        textoBolsa: t.bolsa,
        cantidad: cantidad,
        fechaRequerida: DateTime(2027, 1, 15),
        perfilVersion: 1,
        perfilActualVersion: desactualizado ? 2 : 1,
        perfilDesactualizado: desactualizado,
        generador: 'plantilla',
        comentarioRevision: comentario,
        publicadaEn: publicada ? hoy : null,
        creada: hoy,
        actualizada: hoy,
      );
    }

    _items.addAll([
      ej('1', 'Community Manager', EstadoConvocatoria.borrador),
      ej('2', 'Diseñador Gráfico', EstadoConvocatoria.enRevision, cantidad: 2),
      ej('3', 'Agente de Atención', EstadoConvocatoria.enRevision, desactualizado: true),
      ej('4', 'Analista de Contenidos', EstadoConvocatoria.publicada, publicada: true),
    ]);
  }
}
