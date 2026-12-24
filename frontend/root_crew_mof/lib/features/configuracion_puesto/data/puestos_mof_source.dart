import '../../org_chart/data/api/org_api_client.dart';
import '../../org_chart/data/mappers/org_json.dart';
import '../../org_chart/domain/entities/puesto.dart';
import '../../org_chart/domain/errors/org_exception.dart';
import '../domain/configuracion_puesto.dart';

/// Error al consultar puestos o su ficha MOF.
class PuestosMofException implements Exception {
  const PuestosMofException(this.mensaje, {this.codigo});

  final String mensaje;
  final int? codigo;
}

/// Fuente de puestos y requisitos deseables del MOF para configurar la selección.
abstract interface class PuestosMofSource {
  Future<List<PuestoParaConfigurar>> listarPuestosActivos();

  Future<PuestoMofDeseables> obtenerDeseablesMof(int puestoId);
}

/// Implementación sobre [OrgApiClient] usando los endpoints existentes en develop:
/// - `GET /api/v1/org/puestos`
/// - `GET /api/v1/org/puestos/{puesto_id}/mof`
class PuestosMofDesdeOrgApi implements PuestosMofSource {
  PuestosMofDesdeOrgApi(this._api);

  final OrgApiClient _api;

  @override
  Future<List<PuestoParaConfigurar>> listarPuestosActivos() async {
    try {
      final resultado = <PuestoParaConfigurar>[];
      var pagina = 1;
      while (true) {
        final raw = await _api.get(
          OrgRutas.puestos,
          query: {
            'estado': EstadoPuesto.activo.valorApi,
            'page': pagina,
            'size': 100,
          },
        );
        final pag = OrgJson.pagina(OrgJson.mapa(raw), OrgJson.puestoResumen);
        for (final p in pag.items) {
          resultado.add(
            PuestoParaConfigurar(
              id: p.id,
              codigo: p.codigo,
              nombre: p.nombre,
              areaNombre: p.areaNombre,
              tieneMof: p.tieneMof,
            ),
          );
        }
        if (!pag.hayMas || pagina >= 50) break;
        pagina++;
      }
      return resultado;
    } on OrgException catch (e) {
      throw PuestosMofException(e.mensaje, codigo: e.codigo);
    }
  }

  @override
  Future<PuestoMofDeseables> obtenerDeseablesMof(int puestoId) async {
    try {
      final raw = await _api.get(OrgRutas.mof(puestoId));
      final mof = OrgJson.mof(OrgJson.mapa(raw));
      return PuestoMofDeseables(
        puestoId: puestoId,
        requisitosDeseables: mof.requisitosDeseables,
        versionMof: mof.version,
      );
    } on OrgException catch (e) {
      if (e.codigo == 404) {
        return PuestoMofDeseables(
          puestoId: puestoId,
          requisitosDeseables: const [],
        );
      }
      throw PuestosMofException(e.mensaje, codigo: e.codigo);
    }
  }
}
