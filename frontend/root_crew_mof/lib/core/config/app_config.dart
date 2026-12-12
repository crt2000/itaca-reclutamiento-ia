/// Configuración de la app, leída de `--dart-define` al ejecutar.
///
/// Ejemplos:
///   flutter run -d chrome                                  (datos de ejemplo)
///   flutter run -d chrome --dart-define=USE_MOCK=false     (API real)
///   flutter run -d chrome --dart-define=USE_MOCK=false \
///       --dart-define=API_BASE_URL=http://127.0.0.1:8000
class AppConfig {
  const AppConfig({
    required this.usarMock,
    required this.apiBaseUrl,
    this.token,
  });

  /// true: datos de ejemplo en memoria (assets/mock). false: API real.
  final bool usarMock;

  /// URL del backend FastAPI.
  final String apiBaseUrl;

  /// Token JWT fijo, solo para probar el módulo de puestos sin login. Opcional.
  final String? token;

  factory AppConfig.desdeEntorno() {
    const usarMock = bool.fromEnvironment('USE_MOCK', defaultValue: true);
    const base = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://localhost:8000',
    );
    const token = String.fromEnvironment('API_TOKEN', defaultValue: '');
    return AppConfig(
      usarMock: usarMock,
      apiBaseUrl: base,
      token: token.isEmpty ? null : token,
    );
  }
}
