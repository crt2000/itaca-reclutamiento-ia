import '../../core/config/app_config.dart';
import 'data/api/org_api_client.dart';
import 'data/api/org_dio_api_client.dart';
import 'data/mock/org_mock_api.dart';
import 'data/repositories/org_chart_repository_impl.dart';
import 'domain/repositories/org_chart_repository.dart';

/// Punto único donde se decide si se usan datos de ejemplo o la API real.
class OrgChartModule {
  OrgChartModule._();

  static OrgChartRepository crearRepositorio(AppConfig config) {
    final OrgApiClient api =
        config.usarMock ? OrgMockApi() : OrgDioApiClient.desdeConfig(config);
    return OrgChartRepositoryImpl(api);
  }
}
