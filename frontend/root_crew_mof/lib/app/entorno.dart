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
import '../features/org_chart/data/api/org_api_desde_cliente.dart';
import '../features/org_chart/data/mock/org_mock_api.dart';
import '../features/org_chart/data/repositories/org_chart_repository_impl.dart';
import '../features/org_chart/domain/repositories/org_chart_repository.dart';
import '../features/org_import_export/data/import_export_repository.dart';
import '../features/organigrama/data/organigrama_api.dart';
import '../features/organigrama/data/organigrama_desde_puestos.dart';
import '../features/organigrama/data/organigrama_remoto.dart';
import '../features/recruitment/data/solicitudes_repository_api.dart';
import '../features/recruitment/data/solicitudes_repository_memoria.dart';
import '../features/recruitment/domain/solicitudes_repository.dart';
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
    this.solicitudesDeEjemplo = true,
  })  : accesoDeEjemplo = (accesoDeEjemplo ?? config.usarMock) && servidor != null,
        _cargarTexto = cargarTexto ?? rootBundle.loadString;

  /// Lee la configuración de `--dart-define`.
  ///
  /// Además de las de [AppConfig]:
  ///   USE_MOCK_AUTH        login, empresas, usuarios y auditoría de ejemplo
  ///                        (módulos de Diego). Por defecto, igual que USE_MOCK.
  ///                        Con USE_MOCK=false y USE_MOCK_AUTH=true se entra con
  ///                        los usuarios de ejemplo y se usan los datos reales
  ///                        del backend de Dandy (cada empresa con su tenant_id).
  ///   MOCK_TOKEN_SEGUNDOS  vida del access token de ejemplo (por defecto 900)
  ///   MOCK_SESION_SEGUNDOS vida máxima de la sesión de ejemplo (por defecto 28800 = 8 h)
  ///   USE_MOCK_SOLICITUDES solicitudes de personal de ejemplo (S6-N3). Por defecto
  ///                        true hasta que exista la API de Diego (S6-N1).
  factory Entorno.desdeEntorno() {
    final config = AppConfig.desdeEntorno();
    const definido = bool.hasEnvironment('USE_MOCK_AUTH');
    const valor = bool.fromEnvironment('USE_MOCK_AUTH');
    final accesoDeEjemplo = definido ? valor : config.usarMock;
    const token = int.fromEnvironment('MOCK_TOKEN_SEGUNDOS', defaultValue: 900);
    const sesion = int.fromEnvironment('MOCK_SESION_SEGUNDOS', defaultValue: 28800);
    const solicitudesDeEjemplo = bool.fromEnvironment('USE_MOCK_SOLICITUDES', defaultValue: true);
    return Entorno(
      config: config,
      accesoDeEjemplo: accesoDeEjemplo,
      solicitudesDeEjemplo: solicitudesDeEjemplo,
      servidor: config.usarMock || accesoDeEjemplo
          ? MockServidor(
              duracionToken: const Duration(seconds: token),
              duracionSesion: const Duration(seconds: sesion),
            )
          : null,
    );
  }

  final AppConfig config;

  /// Backend simulado (cuando USE_MOCK o USE_MOCK_AUTH están activos).
  final MockServidor? servidor;

  /// Login, empresas, usuarios y auditoría usan el backend simulado.
  final bool accesoDeEjemplo;

  final ServicioArchivos archivos;
  final Future<String> Function(String ruta) _cargarTexto;

  /// Solicitudes de personal en memoria (no la API de Diego).
  final bool solicitudesDeEjemplo;

  /// Solicitudes de ejemplo por usuario: se conservan entre inicios de sesión.
  final Map<String, SolicitudesRepository> _solicitudesEjemplo = {};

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
          tenantId: sesion.tenantId,
          // Con login de ejemplo, un 401 del backend real no es una sesión vencida.
          alNoAutorizado: ejemplo || !accesoDeEjemplo ? alNoAutorizado : null,
        );
    final acceso = api(ejemplo: accesoDeEjemplo);
    final orgChart = _orgChart(sesion, token: token, alNoAutorizado: alNoAutorizado);
    return ServiciosSesion(
      empresas: EmpresasRepositoryImpl(acceso),
      usuarios: UsuariosRepositoryImpl(acceso),
      auditoria: AuditoriaRepository(acceso),
      importExport: ImportExportRepository(api(ejemplo: datosDeEjemplo)),
      orgChart: orgChart,
      // Con login y puestos reales el organigrama usa la API (estado, validación
      // y guardado). Si algo es de ejemplo, se conserva el borrador en memoria.
      organigrama: accesoDeEjemplo || datosDeEjemplo
          ? OrganigramaDesdePuestos(
              orgChart,
              nombreEmpresa: sesion.tenantNombre,
              memoria:
                  _memoriasOrganigrama.putIfAbsent(sesion.tenantId, MemoriaOrganigrama.new),
              alCambiar: _auditarOrganigrama(sesion),
            )
          : OrganigramaRemoto(
              orgChart,
              OrganigramaApi(api(ejemplo: false)),
              nombreEmpresa: sesion.tenantNombre,
              usuarioId: sesion.usuario.id,
              usuarioNombre: sesion.usuario.nombre,
              unidadId: sesion.usuario.unidadId,
            ),
      archivos: archivos,
      datosDeEjemplo: datosDeEjemplo,
      solicitudes: _solicitudes(sesion, token: token, alNoAutorizado: alNoAutorizado),
      solicitudesDeEjemplo: solicitudesDeEjemplo,
    );
  }

  /// S6-N3: solicitudes de personal del usuario de la sesión.
  SolicitudesRepository _solicitudes(
    Sesion sesion, {
    required String? Function() token,
    required void Function() alNoAutorizado,
  }) {
    if (solicitudesDeEjemplo) {
      return _solicitudesEjemplo.putIfAbsent(
        '${sesion.tenantId}/${sesion.usuario.id}',
        () => SolicitudesRepositoryMemoria(
          solicitante: sesion.usuario.nombre,
          conEjemplos: datosDeEjemplo,
        ),
      );
    }
    return SolicitudesRepositoryApi(
      HttpCliente(
        baseUrl: config.apiBaseUrl,
        token: token,
        alNoAutorizado: accesoDeEjemplo ? null : alNoAutorizado,
      ),
    );
  }

  ApiCliente _cliente({
    required bool ejemplo,
    String? Function()? token,
    String? tenantId,
    void Function()? alNoAutorizado,
  }) {
    final s = servidor;
    if (ejemplo && s != null) return s.cliente(token: token, alNoAutorizado: alNoAutorizado);
    return HttpCliente(
      baseUrl: config.apiBaseUrl,
      token: token,
      tenantId: tenantId,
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
      // API real (S6-A5): mismo cliente HTTP que login, usuarios y auditoría.
      // Envía el token vigente; la empresa la saca el backend del token.
      // Solo con login de ejemplo (USE_MOCK_AUTH=true) se manda X-Tenant-ID,
      // porque el backend no conoce ese token; y un 401 suyo no significa
      // que la sesión venció.
      return OrgChartRepositoryImpl(
        OrgApiDesdeCliente(
          HttpCliente(
            baseUrl: config.apiBaseUrl,
            token: token,
            tenantId: accesoDeEjemplo ? sesion.tenantId : null,
            alNoAutorizado: accesoDeEjemplo ? null : alNoAutorizado,
          ),
        ),
      );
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
    required this.orgChart,
    required this.organigrama,
    required this.archivos,
    this.datosDeEjemplo = false,
    this.solicitudes,
    this.solicitudesDeEjemplo = false,
  });

  final EmpresasRepository empresas;
  final UsuariosRepository usuarios;
  final ImportExportRepository importExport;
  final AuditoriaRepository auditoria;
  final OrgChartRepository orgChart;

  /// Organigrama interactivo (Edu), armado con las áreas y puestos de [orgChart].
  final OrgRepository organigrama;
  final ServicioArchivos archivos;

  /// Puestos e importación usan datos de ejemplo (no el backend real).
  final bool datosDeEjemplo;

  /// Solicitudes de personal (S6-N3). null = la sección no se muestra.
  final SolicitudesRepository? solicitudes;

  /// Las solicitudes usan datos de ejemplo (no la API de Diego).
  final bool solicitudesDeEjemplo;
}
