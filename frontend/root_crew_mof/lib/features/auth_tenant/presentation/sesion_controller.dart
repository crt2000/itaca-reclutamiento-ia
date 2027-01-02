import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/network/api_exception.dart';
import '../domain/entities/sesion.dart';
import '../domain/repositories/auth_tenant_repositories.dart';

/// Estado de la sesión de toda la app.
///
/// - Renueva el access token antes de que venza (sin que el usuario lo note).
/// - Si la renovación falla con 401, o el servidor responde 401 en cualquier
///   pantalla, cierra la sesión y deja el aviso "Tu sesión venció".
class SesionController extends ChangeNotifier {
  SesionController(this._auth, {DateTime Function()? reloj}) : _reloj = reloj ?? DateTime.now;

  final AuthRepository _auth;
  final DateTime Function() _reloj;

  Sesion? _sesion;
  Timer? _renovacion;

  /// Mensaje para la pantalla de login tras un cierre no pedido (sesión vencida)
  /// o tras activar una cuenta.
  String? aviso;

  /// El [aviso] es una buena noticia (cuenta activada), no una advertencia.
  bool avisoEsExito = false;

  Sesion? get sesion => _sesion;
  bool get iniciada => _sesion != null;

  /// Token actual (lo lee el cliente HTTP en cada petición).
  String? get token => _sesion?.accessToken;

  /// Lanza [ApiException] si el login falla (401, 403, sin conexión...).
  Future<void> iniciarSesion({required String email, required String password}) async {
    final s = await _auth.iniciarSesion(email: email, password: password);
    aviso = null;
    _establecer(s);
  }

  /// Activa una cuenta invitada (no inicia sesión: luego se ingresa con la
  /// contraseña nueva). Lanza [ApiException] si el código no sirve.
  Future<void> activarCuenta({required String codigo, required String password}) async {
    await _auth.activarCuenta(codigo: codigo, password: password);
    aviso = 'Tu cuenta quedó activada. Ingresa con tu correo y tu nueva contraseña.';
    avisoEsExito = true;
    notifyListeners();
  }

  /// Cierre pedido por el usuario.
  Future<void> cerrarSesion() async {
    final s = _sesion;
    _limpiar();
    aviso = null;
    notifyListeners();
    if (s != null) {
      try {
        await _auth.cerrarSesion(s);
      } on Object {
        // Si el servidor no responde, la sesión igual se borra de la app.
      }
    }
  }

  /// La sesión dejó de ser válida (401 del servidor o renovación rechazada).
  void sesionVencida() {
    if (_sesion == null) return;
    _limpiar();
    aviso = 'Tu sesión venció. Vuelve a iniciar sesión.';
    avisoEsExito = false;
    notifyListeners();
  }

  void _establecer(Sesion s) {
    _sesion = s;
    _programarRenovacion(s);
    notifyListeners();
  }

  void _programarRenovacion(Sesion s) {
    _renovacion?.cancel();
    final restante = s.expiraEn.difference(_reloj());
    // Renueva al 80 % de la vida del token (mínimo 1 s antes).
    var espera = restante * 0.8;
    if (espera < Duration.zero) espera = Duration.zero;
    _renovacion = Timer(espera, _renovar);
  }

  Future<void> _renovar() async {
    final s = _sesion;
    if (s == null) return;
    try {
      final nueva = await _auth.renovar(s);
      if (!identical(_sesion, s)) return; // se cerró mientras tanto
      _sesion = nueva;
      _programarRenovacion(nueva);
      // No se notifica: el token cambia, pero la pantalla no.
    } on Object catch (e) {
      if (!identical(_sesion, s)) return;
      if (e is ApiException && e.sinConexion && _reloj().isBefore(s.expiraEn)) {
        // Sin conexión: se reintenta en 15 s mientras el token siga vigente.
        _renovacion = Timer(const Duration(seconds: 15), _renovar);
      } else {
        sesionVencida();
      }
    }
  }

  void _limpiar() {
    _renovacion?.cancel();
    _renovacion = null;
    _sesion = null;
  }

  @override
  void dispose() {
    _renovacion?.cancel();
    super.dispose();
  }
}
