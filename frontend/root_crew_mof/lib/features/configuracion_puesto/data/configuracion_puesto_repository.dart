import '../domain/configuracion_puesto.dart';

/// Error al cargar o guardar la configuración del puesto.
class ConfiguracionPuestoException implements Exception {
  const ConfiguracionPuestoException(this.mensaje);

  final String mensaje;
}

/// Repositorio para la configuración de selección por puesto (GDH).
///
/// La API real (S8-2 de Diego) todavía no existe; cuando esté disponible, se
/// agrega aquí la implementación HTTP y se conecta en `Entorno`.
abstract interface class ConfiguracionPuestoRepository {
  Future<ConfiguracionPuesto> cargar(
    int puestoId, {
    List<String> requisitosDeseablesMof = const [],
  });

  Future<ConfiguracionPuesto> guardar(ConfiguracionPuesto configuracion);
}

/// Implementación temporal en memoria para pruebas y demo.
class ConfiguracionPuestoEnMemoria implements ConfiguracionPuestoRepository {
  ConfiguracionPuestoEnMemoria({
    this.demora = const Duration(milliseconds: 250),
    Map<int, ConfiguracionPuesto>? datosIniciales,
  }) : _almacen = Map<int, ConfiguracionPuesto>.from(
          datosIniciales ?? _semillaPorDefecto(),
        );

  final Duration demora;
  final Map<int, ConfiguracionPuesto> _almacen;

  static Map<int, ConfiguracionPuesto> _semillaPorDefecto() => {
        1: ConfiguracionPuesto(
          puestoId: 1,
          pesosDeseables: const [
            PesoRequisitoDeseable(
              requisito: 'Experiencia en campañas pagadas (Meta / Google Ads)',
              peso: 60,
            ),
            PesoRequisitoDeseable(
              requisito: 'Edición básica de video corto',
              peso: 40,
            ),
          ],
          preguntas: const [
            PreguntaPuesto(
              id: 'preg-1',
              texto: '¿Tienes disponibilidad para trabajar en modalidad híbrida?',
              tipo: TipoPreguntaPuesto.siNo,
              obligatoria: true,
            ),
            PreguntaPuesto(
              id: 'preg-2',
              texto: '¿Cuál es tu pretensión salarial mensual (en soles)?',
              tipo: TipoPreguntaPuesto.textoCorto,
              obligatoria: true,
            ),
          ],
          actualizadoEn: DateTime(2026, 12, 22, 9, 0),
        ),
      };

  @override
  Future<ConfiguracionPuesto> cargar(
    int puestoId, {
    List<String> requisitosDeseablesMof = const [],
  }) async {
    if (demora > Duration.zero) {
      await Future<void>.delayed(demora);
    }

    final guardada = _almacen[puestoId];
    if (guardada == null) {
      return ConfiguracionPuesto(
        puestoId: puestoId,
        pesosDeseables: _pesosIniciales(requisitosDeseablesMof),
      );
    }

    if (requisitosDeseablesMof.isEmpty) {
      return guardada;
    }

    final pesosPrevios = {
      for (final item in guardada.pesosDeseables) item.requisito: item.peso,
    };
    final sincronizados = [
      for (final req in requisitosDeseablesMof)
        PesoRequisitoDeseable(
          requisito: req,
          peso: pesosPrevios[req] ?? 0,
        ),
    ];
    return guardada.copyWith(pesosDeseables: sincronizados);
  }

  @override
  Future<ConfiguracionPuesto> guardar(ConfiguracionPuesto configuracion) async {
    if (demora > Duration.zero) {
      await Future<void>.delayed(demora);
    }

    for (final p in configuracion.pesosDeseables) {
      if (p.peso < 0 || p.peso > 100) {
        throw const ConfiguracionPuestoException(
          'Cada peso debe estar entre 0 y 100.',
        );
      }
    }
    for (final q in configuracion.preguntas) {
      if (q.texto.trim().isEmpty) {
        throw const ConfiguracionPuestoException(
          'Todas las preguntas deben tener texto.',
        );
      }
      if (q.tipo == TipoPreguntaPuesto.opcionMultiple && q.opciones.length < 2) {
        throw const ConfiguracionPuestoException(
          'Las preguntas de opción múltiple necesitan al menos 2 opciones.',
        );
      }
    }

    final guardada = configuracion.copyWith(actualizadoEn: DateTime.now());
    _almacen[configuracion.puestoId] = guardada;
    return guardada;
  }

  static List<PesoRequisitoDeseable> _pesosIniciales(List<String> deseables) {
    if (deseables.isEmpty) return const [];
    final base = 100 ~/ deseables.length;
    var resto = 100 % deseables.length;
    return [
      for (final req in deseables)
        PesoRequisitoDeseable(
          requisito: req,
          peso: base + (resto-- > 0 ? 1 : 0),
        ),
    ];
  }
}
