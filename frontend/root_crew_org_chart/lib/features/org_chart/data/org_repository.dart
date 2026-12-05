import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../domain/org_models.dart';

/// Contrato de la capa de datos. Hoy lo implementa el mock; cuando exista la
/// API de Dandy (áreas/puestos) y de Diego (validación) se crea una
/// `ApiOrgRepository` con la misma interfaz y se cambia en `main.dart`.
abstract class OrgRepository {
  Future<Organigrama> cargar();
  Future<void> guardarNodos(List<OrgNodo> nodos);
  Future<({String por, DateTime en})> validar(String usuario);
}

class MockOrgRepository implements OrgRepository {
  static const _asset = 'lib/features/org_chart/data/mock/organigrama_mock.json';

  @override
  Future<Organigrama> cargar() async {
    final raw = await rootBundle.loadString(_asset);
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final nodos = (j['nodos'] as List)
        .map((e) => OrgNodo.fromJson(e as Map<String, dynamic>))
        .toList();
    return Organigrama(nodos: nodos);
  }

  @override
  Future<void> guardarNodos(List<OrgNodo> nodos) async {}

  @override
  Future<({String por, DateTime en})> validar(String usuario) async =>
      (por: usuario, en: DateTime.now());
}
