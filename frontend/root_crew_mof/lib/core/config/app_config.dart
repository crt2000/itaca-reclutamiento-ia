/// Configuración de la app, leída de `--dart-define` al ejecutar.
///
/// Ejemplos:
///   flutter run -d linux                                  (datos de ejemplo)
///   flutter run -d linux --dart-define=USE_MOCK=false     (API real de Dandy)
///   flutter run -d linux --dart-define=USE_MOCK=false \
///       --dart-define=API_BASE_URL=http://localhost:8000 \
///       --dart-define=TENANT_ID=11111111-1111-1111-1111-111111111111
class AppConfig {
  const AppConfig({
    required this.usarMock,
    required this.apiBaseUrl,
    required this.tenantId,
    this.token,
  });

  /// true: datos de ejemplo en memoria (assets/mock). false: API real.
  final bool usarMock;

  /// URL del backend FastAPI de org_mof.
  final String apiBaseUrl;

  /// Empresa a simular con el header X-Tenant-ID. Vacío = tenant de prueba fijo del backend.
  final String tenantId;

  /// Token JWT (cuando esté el login de Diego). Opcional.
  final String? token;

  factory AppConfig.desdeEntorno() {
    const usarMock = bool.fromEnvironment('USE_MOCK', defaultValue: true);
    const base = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://localhost:8000',
    );
    const tenant = String.fromEnvironment('TENANT_ID', defaultValue: '');
    const token = String.fromEnvironment('API_TOKEN', defaultValue: '');
    return AppConfig(
      usarMock: usarMock,
      apiBaseUrl: base,
      tenantId: tenant,
      token: token.isEmpty ? null : token,
    );
  }
}
