import 'package:dio/dio.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:root_crew_org_chart/features/org_chart/data/org_repository.dart';

import '../core/config/app_config.dart';
import '../core/files/servicio_archivos.dart';
import '../core/network/api_cliente.dart';
import '../core/network/http_cliente.dart';
import '../features/audit/data/auditoria_repository.dart';
import '../features/auth_tenant/data/auth_tenant_repositories_impl.dart';
import '../features/auth_tenant/domain/entities/sesion.dart';
import '../features/auth_tenant/domain/repositories/auth_tenant_repositories.dart';
import '../features/org_chart/data/api/org_dio_api_client.dart';
import '../features/org_chart/data/mock/org_mock_api.dart';
import '../features/org_chart/data/repositories/org_chart_repository_impl.dart';
import '../features/org_chart/domain/repositories/org_chart_repository.dart';
import '../features/org_import_export/data/import_export_repository.dart';
import '../features/organigrama/data/organigrama_desde_puestos.dart';
import '../features/solicitudes/data/solicitudes_repository.dart';
import '../mock_backend/mock_servidor.dart';
import '../mock_backend/org_chart_auditado.dart';

/// Punto único donde se decide si la app usa la API real o los datos de ejemplo
/// (USE_MOCK), y donde se arman los repositorios de cada sesión.
class Entorno {
  Entorno({
    required this.config,
    this.servidor,
    bool? accesoDeEjemplo,
    this.archivos = const ServicioArchivosFilePicker(),
    Future<String> Function(String ruta)? cargarTexto,
  })  : accesoDeEjemplo = (accesoDeEjemplo ?? config.usarMock) && servidor != null,
        _cargarTexto = cargarTexto ?? rootBundle.loadString;

  /// Lee la configuración de `--dart-define`.
  ///
  /// USE_MOCK=true (por defecto) usa el backend simulado para todo;
  /// USE_MOCK=false usa la API real para todo (login, empresas, usuarios,
  /// auditoría, puestos e importación). No hay modo mixto: el backend exige un
  /// token real en todas sus rutas.
  ///
  /// Además de las de [AppConfig]:
  ///   MOCK_TOKEN_SEGUNDOS  vida del access token de ejemplo (por defecto 900)
  ///   MOCK_SESION_SEGUNDOS vida máxima de la sesión de ejemplo (por defecto 28800 = 8 h)
  factory Entorno.desdeEntorno() {
    final config = AppConfig.desdeEntorno();
    const token = int.fromEnvironment('MOCK_TOKEN_SEGUNDOS', defaultValue: 900);
    const sesion = int.fromEnvironment('MOCK_SESION_SEGUNDOS', defaultValue: 28800);
    return Entorno(
      config: config,
      servidor: config.usarMock
          ? MockServidor(
              duracionToken: const Duration(seconds: token),
              duracionSesion: const Duration(seconds: sesion),
            )
          : null,
    );
  }

  final AppConfig config;

  /// Backend simulado (cuando USE_MOCK está activo).
  final MockServidor? servidor;

  /// Login, empresas, usuarios y auditoría usan el backend simulado.
  final bool accesoDeEjemplo;

  final ServicioArchivos archivos;
  final Future<String> Function(String ruta) _cargarTexto;

  /// Puestos, importación y exportación usan datos de ejemplo.
  bool get datosDeEjemplo => config.usarMock && servidor != null;

  /// Algo de la app usa datos de ejemplo (se muestra la etiqueta).
  bool get modoEjemplo => datosDeEjemplo || accesoDeEjemplo;

  /// Puestos de ejemplo por empresa: se conservan entre inicios de sesión.
  final Map<String, OrgChartRepository> _orgEjemplo = {};

  static const _seedsPorEmpresa = {
    '11111111-1111-1111-1111-111111111111': OrgMockApi.rutaSeed,
    '22222222-2222-2222-2222-222222222222': 'assets/mock/org_mof_mock_andina.json',
  };

  /// Borrador y validación del organigrama por empresa (mientras la app esté abierta).
  final Map<String, MemoriaOrganigrama> _memoriasOrganigrama = {};

  late final AuthRepository auth = AuthRepositoryImpl(_cliente(ejemplo: accesoDeEjemplo));

  /// Repositorios de una sesión. Todos envían el token vigente y quedan
  /// limitados a la empresa del usuario.
  ServiciosSesion serviciosPara(
    Sesion sesion, {
    required String? Function() token,
    required void Function() alNoAutorizado,
  }) {
    ApiCliente api({required bool ejemplo}) => _cliente(
          ejemplo: ejemplo,
          token: token,
          alNoAutorizado: alNoAutorizado,
        );
    final acceso = api(ejemplo: accesoDeEjemplo);
    final orgChart = _orgChart(sesion, token: token, alNoAutorizado: alNoAutorizado);
    return ServiciosSesion(
      empresas: EmpresasRepositoryImpl(acceso),
      usuarios: UsuariosRepositoryImpl(acceso),
      auditoria: AuditoriaRepository(acceso),
      importExport: ImportExportRepository(api(ejemplo: datosDeEjemplo)),
      solicitudes: SolicitudesRepository(acceso),
      orgChart: orgChart,
      organigrama: OrganigramaDesdePuestos(
        orgChart,
        nombreEmpresa: sesion.tenantNombre,
        memoria: _memoriasOrganigrama.putIfAbsent(sesion.tenantId, MemoriaOrganigrama.new),
        alCambiar: _auditarOrganigrama(sesion),
      ),
      archivos: archivos,
      datosDeEjemplo: datosDeEjemplo,
    );
  }

  ApiCliente _cliente({
    required bool ejemplo,
    String? Function()? token,
    void Function()? alNoAutorizado,
  }) {
    final s = servidor;
    if (ejemplo && s != null) return s.cliente(token: token, alNoAutorizado: alNoAutorizado);
    return HttpCliente(
      baseUrl: config.apiBaseUrl,
      token: token,
      alNoAutorizado: alNoAutorizado,
    );
  }

  /// SOLO modo de ejemplo: anota en la auditoría simulada cada cambio del
  /// organigrama de Edu. Con la API real lo hará el backend (Diego).
  void Function(CambioOrganigrama)? _auditarOrganigrama(Sesion sesion) {
    final s = servidor;
    if (!accesoDeEjemplo || s == null) return null;
    return (c) {
      final usuario = s.usuarioPorId(sesion.usuario.id);
      if (usuario == null) return;
      s.registrarAuditoria(
        tenantId: sesion.tenantId,
        usuario: usuario,
        accion: c.accion,
        entidad: c.entidad,
        entidadId: c.entidadId,
        entidadNombre: c.entidadNombre,
        campo: c.campo,
        valorAnterior: c.valorAnterior,
        valorNuevo: c.valorNuevo,
      );
    };
  }

  OrgChartRepository _orgChart(
    Sesion sesion, {
    required String? Function() token,
    required void Function() alNoAutorizado,
  }) {
    final s = servidor;
    if (!datosDeEjemplo || s == null) {
      // API real: se reutiliza el cliente de Dayana, con un Dio que envía
      // el token vigente (el backend toma la empresa del token).
      final dio = Dio(
        BaseOptions(
          baseUrl: config.apiBaseUrl,
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 20),
        ),
      )..interceptors.add(
          InterceptorsWrapper(
            onRequest: (o, h) {
              final t = token();
              if (t != null) o.headers['Authorization'] = 'Bearer $t';
              h.next(o);
            },
            onError: (e, h) {
              if (e.response?.statusCode == 401) alNoAutorizado();
              h.next(e);
            },
          ),
        );
      return OrgChartRepositoryImpl(OrgDioApiClient(dio));
    }
    final base = _orgEjemplo.putIfAbsent(sesion.tenantId, () {
      final ruta = _seedsPorEmpresa[sesion.tenantId];
      return OrgChartRepositoryImpl(
        OrgMockApi(
          cargarSeed: ruta == null
              ? () async => '{"areas": [], "procesos": [], "puestos": []}'
              : () => _cargarTexto(ruta),
        ),
      );
    });
    // La auditoría de ejemplo solo registra cambios si también el acceso es de ejemplo.
    if (!accesoDeEjemplo) return base;
    return OrgChartRepositoryAuditado(
      base,
      servidor: s,
      tenantId: sesion.tenantId,
      usuarioId: sesion.usuario.id,
    );
  }
}

class ServiciosSesion {
  const ServiciosSesion({
    required this.empresas,
    required this.usuarios,
    required this.importExport,
    required this.auditoria,
    required this.solicitudes,
    required this.orgChart,
    required this.organigrama,
    required this.archivos,
    this.datosDeEjemplo = false,
  });

  final EmpresasRepository empresas;
  final UsuariosRepository usuarios;
  final ImportExportRepository importExport;
  final AuditoriaRepository auditoria;
  final SolicitudesRepository solicitudes;
  final OrgChartRepository orgChart;

  /// Organigrama interactivo (Edu), armado con las áreas y puestos de [orgChart].
  final OrgRepository organigrama;
  final ServicioArchivos archivos;

  /// Puestos e importación usan datos de ejemplo (no el backend real).
  final bool datosDeEjemplo;
}
