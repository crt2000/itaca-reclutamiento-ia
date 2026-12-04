import '../../domain/entities/area.dart';
import '../../domain/entities/ficha_mof.dart';
import '../../domain/entities/pagina.dart';
import '../../domain/entities/proceso.dart';
import '../../domain/entities/puesto.dart';

/// Conversión JSON (contrato de la API) <-> entidades del dominio.
class OrgJson {
  OrgJson._();

  // ---------- JSON -> entidades ----------

  static Area area(Map<String, dynamic> j) => Area(
        id: _entero(j['id']),
        nombre: '${j['nombre'] ?? ''}',
        tipo: TipoArea.desdeApi(j['tipo'] as String?),
        codigo: j['codigo'] as String?,
        descripcion: j['descripcion'] as String?,
        areaPadreId: _enteroONulo(j['area_padre_id']),
        activo: j['activo'] as bool? ?? true,
      );

  static Proceso proceso(Map<String, dynamic> j) => Proceso(
        id: _entero(j['id']),
        codigo: '${j['codigo'] ?? ''}',
        nombre: '${j['nombre'] ?? ''}',
        descripcion: j['descripcion'] as String?,
      );

  static ProcesoVinculado procesoVinculado(Map<String, dynamic> j) =>
      ProcesoVinculado(
        procesoId: _entero(j['proceso_id']),
        codigo: '${j['codigo'] ?? ''}',
        nombre: '${j['nombre'] ?? ''}',
        rol: RolProceso.desdeApi(j['rol'] as String?),
      );

  static FichaMof mof(Map<String, dynamic> j) => FichaMof(
        mision: j['mision'] as String?,
        funcionesPrincipales: _textos(j['funciones_principales']),
        responsabilidades: _textos(j['responsabilidades']),
        competenciasBlandas: _textos(j['competencias_blandas']),
        requisitosMinimos: _textos(j['requisitos_minimos']),
        requisitosDeseables: _textos(j['requisitos_deseables']),
        version: _enteroONulo(j['version']),
        actualizadoEn: _fecha(j['updated_at']),
      );

  static PuestoResumen puestoResumen(Map<String, dynamic> j) => PuestoResumen(
        id: _entero(j['id']),
        codigo: '${j['codigo'] ?? ''}',
        nombre: '${j['nombre'] ?? ''}',
        areaId: _entero(j['area_id']),
        areaNombre: '${j['area_nombre'] ?? ''}',
        estado: EstadoPuesto.desdeApi(j['estado'] as String?),
        tieneMof: j['tiene_mof'] as bool? ?? false,
        reportaAPuestoId: _enteroONulo(j['reporta_a_puesto_id']),
        reportaANombre: j['reporta_a_nombre'] as String?,
        creadoEn: _fecha(j['created_at']),
        actualizadoEn: _fecha(j['updated_at']),
      );

  static PuestoDetalle puestoDetalle(Map<String, dynamic> j) {
    final mofJson = j['mof'];
    final procesosJson = j['procesos'];
    return PuestoDetalle(
      id: _entero(j['id']),
      codigo: '${j['codigo'] ?? ''}',
      nombre: '${j['nombre'] ?? ''}',
      areaId: _entero(j['area_id']),
      areaNombre: '${j['area_nombre'] ?? ''}',
      estado: EstadoPuesto.desdeApi(j['estado'] as String?),
      tieneMof: j['tiene_mof'] as bool? ?? mofJson != null,
      reportaAPuestoId: _enteroONulo(j['reporta_a_puesto_id']),
      reportaANombre: j['reporta_a_nombre'] as String?,
      creadoEn: _fecha(j['created_at']),
      actualizadoEn: _fecha(j['updated_at']),
      mof: mofJson is Map ? mof(mapa(mofJson)) : null,
      procesos: procesosJson is List
          ? procesosJson.map((p) => procesoVinculado(mapa(p))).toList()
          : const [],
    );
  }

  static Pagina<T> pagina<T>(
    Map<String, dynamic> j,
    T Function(Map<String, dynamic>) convertir,
  ) {
    final items = j['items'];
    return Pagina<T>(
      items: items is List ? items.map((i) => convertir(mapa(i))).toList() : <T>[],
      total: _enteroONulo(j['total']) ?? 0,
      pagina: _enteroONulo(j['page']) ?? 1,
      tamano: _enteroONulo(j['size']) ?? 20,
      paginas: _enteroONulo(j['pages']) ?? 0,
    );
  }

  // ---------- entidades -> JSON ----------

  /// Cuerpo de MOFIn.
  static Map<String, dynamic> mofAJson(FichaMof m) => {
        'mision': m.tieneMision ? m.mision!.trim() : null,
        'funciones_principales': m.funcionesPrincipales,
        'responsabilidades': m.responsabilidades,
        'competencias_blandas': m.competenciasBlandas,
        'requisitos_minimos': m.requisitosMinimos,
        'requisitos_deseables': m.requisitosDeseables,
      };

  static List<Map<String, dynamic>> _procesosAJson(List<VinculoProceso> v) => [
        for (final p in v) {'proceso_id': p.procesoId, 'rol': p.rol.valorApi},
      ];

  /// Cuerpo de PuestoCreate (POST /puestos).
  static Map<String, dynamic> puestoACrear(PuestoInput p) {
    final codigo = p.codigo?.trim();
    return {
      'nombre': p.nombre.trim(),
      'codigo': (codigo == null || codigo.isEmpty) ? null : codigo,
      'area_id': p.areaId,
      'reporta_a_puesto_id': p.reportaAPuestoId,
      'estado': p.estado.valorApi,
      'mof': mofAJson(p.mof),
      'procesos': _procesosAJson(p.procesos),
    };
  }

  /// Cuerpo de PuestoUpdate (PATCH /puestos/{id}).
  /// reporta_a_puesto_id se envía siempre: null = quitar el jefe.
  static Map<String, dynamic> puestoAActualizar(PuestoInput p) {
    final codigo = p.codigo?.trim();
    return {
      'nombre': p.nombre.trim(),
      if (codigo != null && codigo.isNotEmpty) 'codigo': codigo,
      'area_id': p.areaId,
      'reporta_a_puesto_id': p.reportaAPuestoId,
      'estado': p.estado.valorApi,
      'mof': mofAJson(p.mof),
      'procesos': _procesosAJson(p.procesos),
    };
  }

  // ---------- auxiliares ----------

  static Map<String, dynamic> mapa(Object? v) {
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return Map<String, dynamic>.from(v);
    throw const FormatException('Se esperaba un objeto JSON');
  }

  static int _entero(Object? v) => _enteroONulo(v) ?? 0;

  static int? _enteroONulo(Object? v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v);
    return null;
  }

  static List<String> _textos(Object? v) =>
      v is List ? v.map((e) => '$e').toList() : const [];

  static DateTime? _fecha(Object? v) =>
      v is String ? DateTime.tryParse(v)?.toLocal() : null;
}
