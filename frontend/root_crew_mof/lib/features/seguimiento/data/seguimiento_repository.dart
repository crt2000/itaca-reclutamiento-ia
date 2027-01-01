import '../domain/seguimiento.dart';

/// El código no existe (o está mal escrito).
class SeguimientoNoEncontrado implements Exception {
  const SeguimientoNoEncontrado();
}

/// Falla al consultar (sin conexión, servidor caído...).
class SeguimientoException implements Exception {
  const SeguimientoException(this.mensaje);
  final String mensaje;
}

/// Consulta pública del estado de una postulación por su código.
///
/// Sin sesión: no necesita login. La API real (S7-2 de Diego) todavía no existe;
/// cuando esté, se agrega aquí una implementación que la llame y se cambia en
/// `Entorno.seguimiento`.
abstract interface class SeguimientoRepository {
  Future<SeguimientoPostulacion> consultar(String codigo);
}

/// Datos de ejemplo: uno por cada etapa.
class SeguimientoEnMemoria implements SeguimientoRepository {
  SeguimientoEnMemoria({this.demora = const Duration(milliseconds: 400)});

  final Duration demora;

  static const codigosDeEjemplo = [
    'POST-2026-0001',
    'POST-2026-0002',
    'POST-2026-0003',
    'POST-2026-0004',
  ];

  static final _datos = <String, SeguimientoPostulacion>{
    'POST-2026-0001': SeguimientoPostulacion(
      codigo: 'POST-2026-0001',
      puesto: 'Community Manager',
      empresa: 'Grupo Ítaca · Marketing',
      etapa: EtapaPostulacion.recibida,
      fechas: {EtapaPostulacion.recibida: DateTime(2026, 12, 16)},
    ),
    'POST-2026-0002': SeguimientoPostulacion(
      codigo: 'POST-2026-0002',
      puesto: 'Agente de Atención',
      empresa: 'Grupo Ítaca · Atención al Cliente',
      etapa: EtapaPostulacion.enRevision,
      fechas: {
        EtapaPostulacion.recibida: DateTime(2026, 12, 14),
        EtapaPostulacion.enRevision: DateTime(2026, 12, 16),
      },
    ),
    'POST-2026-0003': SeguimientoPostulacion(
      codigo: 'POST-2026-0003',
      puesto: 'Diseñador Gráfico',
      empresa: 'Grupo Ítaca · Marketing',
      etapa: EtapaPostulacion.entrevista,
      fechas: {
        EtapaPostulacion.recibida: DateTime(2026, 12, 10),
        EtapaPostulacion.enRevision: DateTime(2026, 12, 12),
        EtapaPostulacion.entrevista: DateTime(2026, 12, 17),
      },
    ),
    'POST-2026-0004': SeguimientoPostulacion(
      codigo: 'POST-2026-0004',
      puesto: 'Analista de Calidad',
      empresa: 'Grupo Ítaca · Conversemos',
      etapa: EtapaPostulacion.finalizada,
      fechas: {
        EtapaPostulacion.recibida: DateTime(2026, 12, 1),
        EtapaPostulacion.enRevision: DateTime(2026, 12, 3),
        EtapaPostulacion.entrevista: DateTime(2026, 12, 8),
        EtapaPostulacion.finalizada: DateTime(2026, 12, 11),
      },
    ),
  };

  /// Ignora espacios y mayúsculas: el postulante lo copia de un correo.
  static String normalizar(String codigo) => codigo.trim().toUpperCase();

  /// Postulaciones hechas en el portal durante esta sesión de la app (S7-3, Dayana).
  final Map<String, SeguimientoPostulacion> _nuevas = {};

  /// S7-3: el portal registra aquí cada postulación nueva (etapa "Recibida").
  void registrar(SeguimientoPostulacion postulacion) =>
      _nuevas[normalizar(postulacion.codigo)] = postulacion;

  @override
  Future<SeguimientoPostulacion> consultar(String codigo) async {
    await Future<void>.delayed(demora);
    final clave = normalizar(codigo);
    final encontrado = _nuevas[clave] ?? _datos[clave];
    if (encontrado == null) throw const SeguimientoNoEncontrado();
    return encontrado;
  }
}
