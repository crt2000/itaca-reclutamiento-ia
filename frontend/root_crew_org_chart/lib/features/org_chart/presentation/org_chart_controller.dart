import 'package:flutter/foundation.dart';

import '../data/org_repository.dart';
import '../domain/org_models.dart';

class OrgChartController extends ChangeNotifier {
  OrgChartController(this._repo);

  final OrgRepository _repo;

  Organigrama? _org;
  bool cargando = true;
  String? error;
  int version = 0; // fuerza reconstrucción del grafo

  /// Rol simulado hasta integrar el login de Isabel/Diego.
  RolUsuario rol = RolUsuario.gerenteUnidad;
  String usuario = 'Gerente Demo';

  int _seq = 1000;

  List<OrgNodo> get nodos => _org?.nodos ?? const [];
  EstadoOrganigrama get estado => _org?.estado ?? EstadoOrganigrama.borrador;
  String? get validadoPor => _org?.validadoPor;
  DateTime? get validadoEn => _org?.validadoEn;
  bool get puedeValidar => rol == RolUsuario.gerenteUnidad;
  bool get puedeEditar =>
      rol == RolUsuario.gerenteUnidad ||
      rol == RolUsuario.adminEmpresa ||
      rol == RolUsuario.analistaGdh;

  OrgNodo? porId(String id) {
    for (final n in nodos) {
      if (n.id == id) return n;
    }
    return null;
  }

  List<OrgNodo> hijosDe(String? id) =>
      nodos.where((n) => n.padreId == id).toList();

  Set<String> descendientesDe(String id) {
    final out = <String>{};
    void visitar(String actual) {
      for (final h in hijosDe(actual)) {
        if (out.add(h.id)) visitar(h.id);
      }
    }

    visitar(id);
    return out;
  }

  Future<void> cargar() async {
    cargando = true;
    notifyListeners();
    try {
      _org = await _repo.cargar();
      error = null;
    } catch (e) {
      error = 'No se pudo cargar el organigrama: $e';
    }
    cargando = false;
    version++;
    notifyListeners();
  }

  void cambiarRol(RolUsuario nuevo) {
    rol = nuevo;
    notifyListeners();
  }

  // --- Edición: cualquier cambio vuelve el estado a borrador ---

  void _huboCambio() {
    final org = _org!;
    org.estado = EstadoOrganigrama.borrador;
    org.validadoPor = null;
    org.validadoEn = null;
    version++;
    _repo.guardarNodos(org.nodos);
    notifyListeners();
  }

  OrgNodo agregar({
    required TipoNodo tipo,
    required String nombre,
    required String? padreId,
  }) {
    final n = OrgNodo(
      id: 'n${_seq++}',
      tipo: tipo,
      nombre: nombre.trim(),
      padreId: padreId,
    );
    _org!.nodos.add(n);
    _huboCambio();
    return n;
  }

  void renombrar(String id, String nombre) {
    porId(id)?.nombre = nombre.trim();
    _huboCambio();
  }

  /// Devuelve false si el movimiento crearía un ciclo o es sobre sí mismo.
  bool mover(String id, String? nuevoPadreId) {
    if (nuevoPadreId == id) return false;
    if (nuevoPadreId != null && descendientesDe(id).contains(nuevoPadreId)) {
      return false;
    }
    final n = porId(id);
    if (n == null) return false;
    n.padreId = nuevoPadreId;
    _huboCambio();
    return true;
  }

  /// Elimina el nodo y todo su subárbol. Devuelve cuántos nodos se eliminaron.
  int eliminar(String id) {
    final ids = {id, ...descendientesDe(id)};
    _org!.nodos.removeWhere((n) => ids.contains(n.id));
    _huboCambio();
    return ids.length;
  }

  // --- Demo automática (para grabar el video de entrega) ---

  String? aviso;
  bool demoEnCurso = false;

  Future<void> reproducirDemo() async {
    if (demoEnCurso || _org == null) return;
    demoEnCurso = true;
    rol = RolUsuario.gerenteUnidad;

    Future<void> paso(String texto, void Function() accion,
        {int antes = 3, int despues = 8}) async {
      aviso = texto;
      notifyListeners();
      await Future<void>.delayed(Duration(seconds: antes));
      accion();
      await Future<void>.delayed(Duration(seconds: despues));
    }

    await paso('1. Organigrama de ejemplo: 18 nodos, estado BORRADOR', () {},
        despues: 7);
    late OrgNodo nuevo;
    await paso('2. Agregar el puesto "Diseñador Web" bajo Jefe de Marketing',
        () => nuevo = agregar(
            tipo: TipoNodo.puesto, nombre: 'Diseñador Web', padreId: 'p2'));
    await paso('3. Mover "Diseñador Web" bajo Jefe de Conversemos',
        () => mover(nuevo.id, 'p6'));
    await paso('4. Validar organigrama (queda registrado quién y cuándo)',
        () => validar(),
        despues: 10);
    await paso('5. Cualquier cambio vuelve el estado a BORRADOR',
        () => renombrar('p4', 'Community Manager Senior'));
    await paso('6. Eliminar un puesto con sus dependientes', () => eliminar('a5'),
        despues: 7);
    aviso = null;
    demoEnCurso = false;
    notifyListeners();
  }

  // --- Validación oficial ---

  Future<bool> validar() async {
    if (!puedeValidar || _org == null) return false;
    final r = await _repo.validar(usuario);
    _org!
      ..estado = EstadoOrganigrama.validado
      ..validadoPor = r.por
      ..validadoEn = r.en;
    version++;
    notifyListeners();
    return true;
  }
}
