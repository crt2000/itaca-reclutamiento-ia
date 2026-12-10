import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../domain/org_models.dart';

/// Contrato de la capa de datos. Hoy lo implementa el mock; cuando exista la
/// API de Dandy (áreas/puestos) y de Diego (validación) se crea una
/// `ApiOrgRepository` con la misma interfaz y se cambia en `main.dart`.
/// Error al guardar o validar contra el backend; [mensaje] es para el usuario.
class OrgRepoException implements Exception {
  const OrgRepoException(this.mensaje);
  final String mensaje;
  @override
  String toString() => mensaje;
}

/// El backend respondió 409: el organigrama cambió desde que se consultó.
class OrgConflictoException extends OrgRepoException {
  const OrgConflictoException(super.mensaje);
}

/// Marca a los repositorios cuya fuente de verdad es el backend: tras guardar
/// o validar, el controlador vuelve a consultar el organigrama (ids reales,
/// estado y revisión nuevos). Los de ejemplo no la implementan.
abstract interface class OrgRepoRemoto {}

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
