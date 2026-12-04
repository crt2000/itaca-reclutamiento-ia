import '../entities/puesto.dart';

/// Claves de los errores por campo que devuelve [validarPuesto].
class CampoPuesto {
  CampoPuesto._();

  static const nombre = 'nombre';
  static const codigo = 'codigo';
  static const area = 'area';
  static const reportaA = 'reporta_a';
  static const mision = 'mision';
  static const funciones = 'funciones';
  static const responsabilidades = 'responsabilidades';
  static const competencias = 'competencias';
  static const requisitosMinimos = 'requisitos_minimos';
  static const requisitosDeseables = 'requisitos_deseables';
}

/// Valida en pantalla las mismas reglas que valida el backend (422),
/// para mostrar el error junto al campo antes de enviar.
///
/// [puestoId]: id del puesto que se edita (null al crear).
/// [subordinados]: puestos que dependen de él (directa o indirectamente).
Map<String, String> validarPuesto(
  PuestoInput p, {
  int? puestoId,
  Set<int> subordinados = const {},
}) {
  final errores = <String, String>{};

  final nombre = p.nombre.trim();
  if (nombre.isEmpty) {
    errores[CampoPuesto.nombre] = 'El nombre del puesto es obligatorio.';
  } else if (nombre.length > 150) {
    errores[CampoPuesto.nombre] = 'Máximo 150 caracteres.';
  }

  if ((p.codigo?.trim().length ?? 0) > 30) {
    errores[CampoPuesto.codigo] = 'Máximo 30 caracteres.';
  }

  if (p.areaId == null) {
    errores[CampoPuesto.area] = 'Selecciona el área del puesto.';
  }

  final jefe = p.reportaAPuestoId;
  if (jefe != null && puestoId != null && jefe == puestoId) {
    errores[CampoPuesto.reportaA] = 'Un puesto no puede reportarse a sí mismo.';
  } else if (jefe != null && subordinados.contains(jefe)) {
    errores[CampoPuesto.reportaA] =
        'Ese puesto depende de este: se formaría un ciclo en la línea de mando.';
  }

  if ((p.mof.mision?.length ?? 0) > 2000) {
    errores[CampoPuesto.mision] = 'Máximo 2000 caracteres.';
  }

  if (p.mof.funcionesPrincipales.isEmpty) {
    errores[CampoPuesto.funciones] = 'Agrega al menos una función principal.';
  }

  final listas = <String, List<String>>{
    CampoPuesto.funciones: p.mof.funcionesPrincipales,
    CampoPuesto.responsabilidades: p.mof.responsabilidades,
    CampoPuesto.competencias: p.mof.competenciasBlandas,
    CampoPuesto.requisitosMinimos: p.mof.requisitosMinimos,
    CampoPuesto.requisitosDeseables: p.mof.requisitosDeseables,
  };
  listas.forEach((campo, valores) {
    if (errores.containsKey(campo)) return;
    if (valores.length > 50) {
      errores[campo] = 'Máximo 50 elementos.';
    } else if (valores.any((v) => v.length > 500)) {
      errores[campo] = 'Cada elemento admite máximo 500 caracteres.';
    }
  });

  return errores;
}

/// Todos los puestos que dependen de [puestoId] en la línea de mando.
Set<int> subordinadosDe(int puestoId, List<PuestoResumen> puestos) {
  final resultado = <int>{};
  final pendientes = <int>[puestoId];
  while (pendientes.isNotEmpty) {
    final jefe = pendientes.removeLast();
    for (final p in puestos.where((p) => p.reportaAPuestoId == jefe)) {
      if (p.id != puestoId && resultado.add(p.id)) pendientes.add(p.id);
    }
  }
  return resultado;
}
