import '../domain/oferta_publica.dart';
import '../domain/postulacion.dart';
import '../domain/postulacion_repository.dart';
import '../domain/validaciones_postulacion.dart';

/// Portal público con datos de ejemplo (mientras no exista la API S7-2 de Diego).
///
/// Aplica las mismas reglas que pide la guía para el backend: consentimiento
/// obligatorio, CV PDF/DOCX de hasta 5 MB con su tipo real, una postulación por
/// documento y convocatoria. Cada postulación nueva se avisa con [alRegistrar]
/// para que el seguimiento de Edu (S7-4) la encuentre por su código.
class PostulacionEnMemoria implements PostulacionRepository {
  PostulacionEnMemoria({
    this.alRegistrar,
    this.latencia = const Duration(milliseconds: 400),
    DateTime Function()? reloj,
  }) : _reloj = reloj ?? DateTime.now;

  final void Function(ConfirmacionPostulacion confirmacion)? alRegistrar;
  final Duration latencia;
  final DateTime Function() _reloj;

  int _siguiente = 101;

  /// "id de oferta / documento" ya usados.
  final Set<String> _documentos = {};

  /// Postulaciones recibidas (para revisarlas en las pruebas).
  final List<NuevaPostulacion> recibidas = [];

  static const consentimiento = Consentimiento(
    version: '2026-12-v1',
    texto: 'Autorizo a Grupo Ítaca a tratar mis datos personales (nombres, documento, '
        'contacto, CV y respuestas) con la única finalidad de evaluar mi postulación a '
        'esta convocatoria y a otras similares durante 12 meses, conforme a la Ley N.º '
        '29733 de Protección de Datos Personales y su reglamento.\n\n'
        'Mis datos no se compartirán con terceros ajenos al proceso de selección. Puedo '
        'ejercer mis derechos de acceso, rectificación, cancelación y oposición escribiendo '
        'a datospersonales@grupoitaca.test.\n\n'
        'La evaluación inicial de mi CV puede apoyarse en herramientas de inteligencia '
        'artificial, pero ninguna decisión se toma sin la revisión de una persona del '
        'equipo de Gestión de Desarrollo Humano.',
  );

  static final List<OfertaPublica> _ofertas = [
    OfertaPublica(
      id: 'c-004',
      titulo: 'Analista de Contenidos – Grupo Ítaca',
      puesto: 'Analista de Contenidos',
      empresa: 'Grupo Ítaca',
      unidad: 'Marketing',
      ubicacion: 'Piura',
      modalidad: 'Híbrido',
      vacantes: 1,
      publicadaEn: DateTime(2026, 12, 18),
      cierraEn: DateTime(2027, 1, 15),
      descripcion: 'Buscamos una persona creativa para crear los contenidos de nuestra '
          'marca en web, redes y campañas.\n\n'
          'Funciones principales:\n'
          '- Redactar textos para web, redes y campañas.\n'
          '- Mantener el calendario editorial.\n'
          '- Medir el rendimiento de los contenidos.\n\n'
          'Requisitos mínimos:\n'
          '- Bachiller en Comunicación o Periodismo.\n'
          '- 2 años en redacción de contenidos.\n\n'
          'Deseable:\n'
          '- Conocimientos de SEO.\n\n'
          'Ofrecemos: planilla desde el primer día, horario de lunes a viernes y línea de carrera.',
      preguntas: const [
        PreguntaPostulacion(
          id: 'p-1',
          texto: '¿Tienes disponibilidad para trabajar en modalidad híbrida en Piura?',
          tipo: TipoPregunta.siNo,
        ),
        PreguntaPostulacion(
          id: 'p-2',
          texto: '¿Cuántos años de experiencia tienes redactando contenidos?',
          tipo: TipoPregunta.opcionMultiple,
          opciones: ['Menos de 1 año', '1 a 2 años', '3 a 5 años', 'Más de 5 años'],
        ),
        PreguntaPostulacion(
          id: 'p-3',
          texto: 'Cuéntanos de una campaña o contenido del que te sientas orgulloso(a).',
          tipo: TipoPregunta.textoLargo,
        ),
        PreguntaPostulacion(
          id: 'p-4',
          texto: 'Enlace a tu portafolio (opcional)',
          obligatoria: false,
        ),
      ],
      consentimiento: consentimiento,
    ),
    OfertaPublica(
      id: 'c-101',
      titulo: 'Agentes de Atención – Conversemos',
      puesto: 'Agente de Atención',
      empresa: 'Grupo Ítaca',
      unidad: 'Conversemos · Atención al Cliente',
      ubicacion: 'Piura',
      modalidad: 'Presencial',
      vacantes: 3,
      publicadaEn: DateTime(2026, 12, 20),
      cierraEn: DateTime(2027, 1, 10),
      descripcion: 'Únete a nuestro equipo de atención: resolverás las consultas de '
          'nuestros clientes por teléfono, chat y correo.\n\n'
          'Funciones principales:\n'
          '- Atender consultas por teléfono, chat y correo.\n'
          '- Registrar cada atención en el sistema.\n'
          '- Derivar los reclamos al coordinador.\n\n'
          'Requisitos mínimos:\n'
          '- Secundaria completa.\n'
          '- 6 meses en atención al cliente.\n\n'
          'Ofrecemos: capacitación pagada, bonos por desempeño y turnos fijos.',
      preguntas: const [
        PreguntaPostulacion(
          id: 'p-1',
          texto: '¿En qué turno puedes trabajar?',
          tipo: TipoPregunta.opcionMultiple,
          opciones: ['Mañana', 'Tarde', 'Cualquiera'],
        ),
        PreguntaPostulacion(
          id: 'p-2',
          texto: '¿Tienes experiencia atendiendo clientes por chat o redes sociales?',
          tipo: TipoPregunta.siNo,
        ),
      ],
      consentimiento: consentimiento,
    ),
    OfertaPublica(
      id: 'c-102',
      titulo: 'Diseñador Web – Conversemos',
      puesto: 'Diseñador Web',
      empresa: 'Grupo Ítaca',
      unidad: 'Conversemos · Canales Digitales',
      ubicacion: 'Remoto (Perú)',
      modalidad: 'Remoto',
      vacantes: 1,
      publicadaEn: DateTime(2026, 12, 22),
      cierraEn: DateTime(2027, 1, 20),
      descripcion: 'Diseñarás y mantendrás la experiencia de nuestros canales web de '
          'autoservicio.\n\n'
          'Requisitos mínimos:\n'
          '- Técnico o bachiller en Diseño o Computación.\n'
          '- Dominio de Figma y HTML/CSS.\n\n'
          'Deseable:\n'
          '- Conocimientos de accesibilidad web.',
      preguntas: const [
        PreguntaPostulacion(
          id: 'p-1',
          texto: '¿Cuál es tu pretensión salarial mensual (S/)?',
        ),
      ],
      consentimiento: consentimiento,
    ),
  ];

  /// ids de ejemplo (para la pantalla y las pruebas).
  static List<String> get idsDeEjemplo => [for (final o in _ofertas) o.id];

  @override
  Future<List<OfertaPublica>> ofertas() async {
    await _esperar();
    return [..._ofertas]..sort((a, b) =>
        (b.publicadaEn ?? DateTime(2000)).compareTo(a.publicadaEn ?? DateTime(2000)));
  }

  @override
  Future<OfertaPublica> oferta(String id) async {
    await _esperar();
    return _buscar(id);
  }

  @override
  Future<ConfirmacionPostulacion> postular(NuevaPostulacion p) async {
    await _esperar();
    final o = _buscar(p.ofertaId);

    // Mismas reglas que el backend (S7-2).
    if (!p.consentimientoAceptado || p.consentimientoVersion != o.consentimiento.version) {
      throw const PostulacionException(
        'Debes aceptar el tratamiento de tus datos para postular.',
        codigo: 422,
      );
    }
    final errorCv = validarCv(p.cv);
    if (errorCv != null) throw PostulacionException(errorCv, codigo: 422);
    final errores = {
      ...validarDatos(p.datos),
      ...validarRespuestas(o.preguntas, p.respuestas),
    };
    if (errores.isNotEmpty) {
      throw PostulacionException(errores.values.first, codigo: 422);
    }
    final clave = '${o.id}/${p.datos.tipoDocumento.valorApi}-${p.datos.numeroDocumento.trim()}';
    if (_documentos.contains(clave)) {
      throw const PostulacionException(
        'Ya postulaste a esta convocatoria con ese documento. '
        'Usa tu código de seguimiento para ver cómo va.',
        codigo: 409,
      );
    }

    _documentos.add(clave);
    recibidas.add(p);
    final ahora = _reloj();
    final confirmacion = ConfirmacionPostulacion(
      codigo: 'POST-${ahora.year}-${(_siguiente++).toString().padLeft(4, '0')}',
      puesto: o.puesto,
      empresa: [o.empresa, if (o.unidad != null) o.unidad!].join(' · '),
      recibidaEn: ahora,
      email: p.datos.email.trim(),
    );
    alRegistrar?.call(confirmacion);
    return confirmacion;
  }

  OfertaPublica _buscar(String id) {
    for (final o in _ofertas) {
      if (o.id == id) return o;
    }
    throw const PostulacionException('Esta convocatoria ya no está disponible.', codigo: 404);
  }

  Future<void> _esperar() async {
    if (latencia > Duration.zero) await Future<void>.delayed(latencia);
  }
}
