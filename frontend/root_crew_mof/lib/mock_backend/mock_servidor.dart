import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;

import '../core/network/api_cliente.dart';
import '../core/network/api_exception.dart';
import '../features/auth_tenant/domain/entities/rol.dart';
import 'rutas_auditoria.dart';
import 'rutas_auth_tenant.dart';
import 'rutas_importacion.dart';
import 'rutas_requerimientos.dart';

/// Backend simulado en memoria para trabajar sin servidor (USE_MOCK=true).
///
/// Imita el contrato de la API: valida el token de cada petición, aplica los
/// permisos por rol (403), aísla los datos por empresa (404 si el registro es
/// de otra) y responde los mismos JSON y códigos de error.
///
/// Los cambios se pierden al recargar la app (no hay base de datos).
class MockServidor {
  MockServidor({
    Future<String> Function(String ruta)? cargarTexto,
    Future<Uint8List> Function(String ruta)? cargarBytes,
    this.latencia = const Duration(milliseconds: 300),
    this.duracionToken = const Duration(minutes: 15),
    this.duracionSesion = const Duration(hours: 8),
    DateTime Function()? reloj,
  })  : _cargarTexto = cargarTexto ?? rootBundle.loadString,
        _cargarBytes = cargarBytes ??
            ((ruta) async => (await rootBundle.load(ruta)).buffer.asUint8List()),
        reloj = reloj ?? DateTime.now;

  static const rutaDatos = 'assets/mock/hub_mock.json';
  static const rutaLotes = 'assets/mock/importacion_mock.json';
  static const carpetaArchivos = 'assets/mock/archivos';

  final Future<String> Function(String ruta) _cargarTexto;
  final Future<Uint8List> Function(String ruta) _cargarBytes;

  /// Retardo simulado para ver los indicadores de carga.
  final Duration latencia;

  /// Vida del access token (el frontend lo renueva antes de que venza).
  final Duration duracionToken;

  /// Vida máxima de la sesión (refresh token). Al pasar, la sesión vence.
  final Duration duracionSesion;

  final DateTime Function() reloj;

  // ------------------------------------------------------------- Estado

  String passwordDemo = '';
  final List<Map<String, dynamic>> empresas = [];
  final List<Map<String, dynamic>> usuarios = [];
  final List<Map<String, dynamic>> auditoria = [];
  final List<Map<String, dynamic>> requerimientos = [];

  /// Invitaciones pendientes: código de un solo uso → {usuario_id, vence}.
  /// El backend real lo envía por correo; aquí se consulta directamente.
  final Map<String, Map<String, dynamic>> invitaciones = {};

  /// Lotes de importación por id (incluye `tenant_id`).
  final Map<String, Map<String, dynamic>> lotes = {};

  /// Respuestas reales del backend de Dandy: 'con_errores' y 'valido'.
  Map<String, dynamic> lotesModelo = {};

  final Map<String, _Token> _accesos = {};
  final Map<String, _Token> _refrescos = {};
  final _azar = Random.secure();
  int _secuencia = 1000;
  Future<void>? _carga;

  /// Cliente que las pantallas usan como si fuera la API.
  ApiCliente cliente({String? Function()? token, void Function()? alNoAutorizado}) =>
      _MockCliente(this, token, alNoAutorizado);

  Future<void> preparar() => _carga ??= _cargar();

  Future<void> _cargar() async {
    final datos = jsonDecode(await _cargarTexto(rutaDatos)) as Map<String, dynamic>;
    passwordDemo = '${datos['password_demo']}';
    List<Map<String, dynamic>> lista(String clave) =>
        [for (final e in datos[clave] as List) copia(e as Map)];
    empresas.addAll(lista('empresas'));
    usuarios.addAll(lista('usuarios'));
    auditoria.addAll(lista('auditoria'));
    if (datos['requerimientos'] != null) requerimientos.addAll(lista('requerimientos'));
    lotesModelo = jsonDecode(await _cargarTexto(rutaLotes)) as Map<String, dynamic>;
  }

  Future<Uint8List> archivo(String nombre) => _cargarBytes('$carpetaArchivos/$nombre');

  // ------------------------------------------------------------- Utilidades

  static Map<String, dynamic> copia(Map<dynamic, dynamic> m) =>
      jsonDecode(jsonEncode(m)) as Map<String, dynamic>;

  String nuevoId(String prefijo) => '$prefijo-${++_secuencia}';

  String uuid() {
    String h(int n) =>
        List.generate(n, (_) => _azar.nextInt(16).toRadixString(16)).join();
    return '${h(8)}-${h(4)}-4${h(3)}-a${h(3)}-${h(12)}';
  }

  String ahoraIso() => reloj().toUtc().toIso8601String();

  Map<String, dynamic>? empresaPorId(String? id) =>
      empresas.where((e) => e['id'] == id).firstOrNull;

  Map<String, dynamic>? usuarioPorId(String? id) =>
      usuarios.where((u) => u['id'] == id).firstOrNull;

  /// Agrega un registro al historial de auditoría de una empresa.
  void registrarAuditoria({
    required String tenantId,
    required Map<String, dynamic> usuario,
    required String accion,
    required String entidad,
    required String entidadId,
    required String entidadNombre,
    String? campo,
    String? valorAnterior,
    String? valorNuevo,
  }) {
    var fecha = reloj();
    for (final registro in auditoria) {
      if (registro['tenant_id'] != tenantId) continue;
      final anterior = DateTime.tryParse('${registro['fecha']}');
      if (anterior != null && !fecha.isAfter(anterior)) {
        fecha = anterior.add(const Duration(microseconds: 1)).toUtc();
      }
    }

    auditoria.add({
      'id': nuevoId('a'),
      'tenant_id': tenantId,
      'fecha': fecha.toUtc().toIso8601String(),
      'usuario': {'id': usuario['id'], 'nombre': usuario['nombre']},
      'accion': accion,
      'entidad': entidad,
      'entidad_id': entidadId,
      'entidad_nombre': entidadNombre,
      'campo': campo,
      'valor_anterior': valorAnterior,
      'valor_nuevo': valorNuevo,
    });
  }

  /// Crea el código de activación de un usuario invitado (vence en 24 h).
  String invitar(String usuarioId) {
    invitaciones.removeWhere((_, i) => i['usuario_id'] == usuarioId);
    final codigo = _token();
    invitaciones[codigo] = {
      'usuario_id': usuarioId,
      'vence': reloj().add(const Duration(hours: 24)),
    };
    return codigo;
  }

  /// Último código vigente de un usuario (para la demo sin correo).
  String? codigoDe(String usuarioId) =>
      invitaciones.entries.where((e) => e.value['usuario_id'] == usuarioId).lastOrNull?.key;

  /// Usuario dueño de un access token vigente (null si no existe o venció).
  Map<String, dynamic>? usuarioDeToken(String? token) {
    final t = token == null ? null : _accesos[token];
    if (t == null || !reloj().isBefore(t.vence)) return null;
    return usuarioPorId(t.usuarioId);
  }

  // ------------------------------------------------------------- Tokens

  String _token() =>
      base64Url.encode(List<int>.generate(24, (_) => _azar.nextInt(256))).replaceAll('=', '');

  /// Emite access + refresh token. [venceSesion] se conserva al renovar.
  Map<String, dynamic> emitirSesion(Map<String, dynamic> usuario, {DateTime? venceSesion}) {
    final ahora = reloj();
    final fin = venceSesion ?? ahora.add(duracionSesion);
    var vida = duracionToken;
    if (ahora.add(vida).isAfter(fin)) vida = fin.difference(ahora);
    final acceso = 'mock.${_token()}';
    final refresco = 'mockr.${_token()}';
    _accesos[acceso] = _Token(usuario['id'] as String, ahora.add(vida), refresco);
    _refrescos[refresco] = _Token(usuario['id'] as String, fin, acceso);
    final empresa = empresaPorId(usuario['tenant_id'] as String?);
    return {
      'access_token': acceso,
      'refresh_token': refresco,
      'token_type': 'bearer',
      'expires_in': max(1, vida.inSeconds),
      'usuario': usuarioPublico(usuario),
      'tenant': {'id': empresa?['id'], 'nombre': empresa?['nombre']},
    };
  }

  /// Renueva la sesión (rota el refresh token). 401 si venció o no existe.
  Map<String, dynamic> renovarSesion(String? refresco) {
    final t = refresco == null ? null : _refrescos.remove(refresco);
    if (t == null || !reloj().isBefore(t.vence)) {
      if (t != null) _accesos.remove(t.par);
      throw const ApiException('Tu sesión venció. Vuelve a iniciar sesión.', codigo: 401);
    }
    _accesos.remove(t.par);
    final usuario = usuarioPorId(t.usuarioId);
    if (usuario == null || usuario['activo'] != true) {
      throw const ApiException('Tu usuario fue desactivado.', codigo: 401);
    }
    return emitirSesion(usuario, venceSesion: t.vence);
  }

  void cerrarSesion(String? refresco) {
    final t = refresco == null ? null : _refrescos.remove(refresco);
    if (t != null) _accesos.remove(t.par);
  }

  /// Cierra todas las sesiones de un usuario (al desactivarlo).
  void revocarSesionesDe(String usuarioId) {
    _accesos.removeWhere((_, t) => t.usuarioId == usuarioId);
    _refrescos.removeWhere((_, t) => t.usuarioId == usuarioId);
  }

  static Map<String, dynamic> usuarioPublico(Map<String, dynamic> u) => {
        for (final e in u.entries)
          if (e.key != 'password' && e.key != 'pendiente') e.key: e.value,
      };

  // ------------------------------------------------------------- Atención

  Future<dynamic> atender(MockPeticion p) async {
    await preparar();
    if (latencia > Duration.zero) await Future<void>.delayed(latencia);

    const base = '${Rutas.base}/';
    if (!p.ruta.startsWith(base)) {
      throw ApiException('Ruta no soportada por el mock: ${p.ruta}', codigo: 404);
    }
    final s = p.ruta.substring(base.length).split('/').where((x) => x.isNotEmpty).toList();

    // Rutas públicas (sin token).
    final publica = RutasAuthTenant.publica(this, p, s);
    if (publica != null) return publica.valor;

    final usuario = usuarioDeToken(p.token);
    if (usuario == null || usuario['activo'] != true) {
      throw const ApiException(
        'Tu sesión no es válida o venció. Vuelve a iniciar sesión.',
        codigo: 401,
      );
    }
    final ctx = MockContexto(usuario);

    for (final modulo in [
      RutasAuthTenant.protegida,
      RutasImportacion.manejar,
      RutasAuditoria.manejar,
      RutasRequerimientos.manejar,
    ]) {
      final r = await modulo(this, p, s, ctx);
      if (r != null) return r.valor;
    }
    throw ApiException('El mock no implementa ${p.metodo} ${p.ruta}', codigo: 404);
  }
}

/// Usuario que hace la petición (ya autenticado).
class MockContexto {
  MockContexto(this.usuario);

  final Map<String, dynamic> usuario;

  String get tenantId => usuario['tenant_id'] as String;
  Rol get rol => Rol.desdeApi(usuario['rol'] as String?);

  /// 403 si el rol no puede usar el módulo (igual que haría el backend).
  void exigir(Modulo modulo) {
    if (!Permisos.puedeVer(rol, modulo)) {
      throw const ApiException('No tienes permiso para esta acción.', codigo: 403);
    }
  }
}

/// Respuesta de un manejador. `null` = la ruta no es de ese módulo.
class MockRespuesta {
  const MockRespuesta(this.valor);

  final Object? valor;
}

class MockPeticion {
  const MockPeticion({
    required this.metodo,
    required this.ruta,
    this.query = const {},
    this.body,
    this.token,
    this.archivoNombre,
    this.archivoBytes,
  });

  final String metodo;
  final String ruta;
  final Map<String, dynamic> query;
  final Object? body;
  final String? token;
  final String? archivoNombre;
  final Uint8List? archivoBytes;

  Map<String, dynamic> get cuerpo =>
      body is Map ? Map<String, dynamic>.from(body as Map) : <String, dynamic>{};

  String? q(String clave) {
    final v = query[clave];
    if (v == null) return null;
    final t = '$v'.trim();
    return t.isEmpty ? null : t;
  }

  int qEntero(String clave, int porDefecto) => int.tryParse(q(clave) ?? '') ?? porDefecto;
}

/// Página con el mismo formato del backend: {items, total, page, size, pages}.
Map<String, dynamic> paginar(List<Map<String, dynamic>> todos, MockPeticion p) {
  final size = p.qEntero('size', 20).clamp(1, 100);
  final page = max(1, p.qEntero('page', 1));
  final inicio = (page - 1) * size;
  return {
    'items': todos.skip(inicio).take(size).toList(),
    'total': todos.length,
    'page': page,
    'size': size,
    'pages': todos.isEmpty ? 0 : (todos.length / size).ceil(),
  };
}

/// Datos inválidos (422) con el detalle del campo, como `RequestValidationError`.
ApiException invalido(String mensaje, {String? campo}) => ApiException(
      mensaje,
      codigo: 422,
      detalles: [
        if (campo != null) {'campo': campo, 'motivo': mensaje},
      ],
    );

class _Token {
  _Token(this.usuarioId, this.vence, this.par);

  final String usuarioId;
  final DateTime vence;

  /// Token emparejado (el refresh de un access o el access de un refresh).
  final String par;
}

class _MockCliente implements ApiCliente {
  _MockCliente(this._s, this._token, this._alNoAutorizado);

  final MockServidor _s;
  final String? Function()? _token;
  final void Function()? _alNoAutorizado;

  Future<dynamic> _enviar(MockPeticion p) async {
    try {
      // Copia el cuerpo: el mock nunca comparte objetos con la pantalla.
      return jsonDecode(jsonEncode(await _s.atender(p)));
    } on ApiException catch (e) {
      if (e.codigo == 401 && !p.ruta.startsWith('${Rutas.base}/auth/')) {
        _alNoAutorizado?.call();
      }
      rethrow;
    }
  }

  MockPeticion _p(String metodo, String ruta, {Map<String, dynamic>? query, Object? body}) =>
      MockPeticion(
        metodo: metodo,
        ruta: ruta,
        query: query ?? const {},
        body: body == null ? null : jsonDecode(jsonEncode(body)),
        token: _token?.call(),
      );

  @override
  Future<dynamic> get(String ruta, {Map<String, dynamic>? query}) =>
      _enviar(_p('GET', ruta, query: query));

  @override
  Future<dynamic> post(String ruta, {Object? body}) => _enviar(_p('POST', ruta, body: body));

  @override
  Future<dynamic> patch(String ruta, {Object? body}) => _enviar(_p('PATCH', ruta, body: body));

  @override
  Future<dynamic> put(String ruta, {Object? body}) => _enviar(_p('PUT', ruta, body: body));

  @override
  Future<void> delete(String ruta) => _enviar(_p('DELETE', ruta));

  @override
  Future<dynamic> subirArchivo(
    String ruta, {
    required String nombreArchivo,
    required Uint8List bytes,
    String campo = 'archivo',
  }) =>
      _enviar(
        MockPeticion(
          metodo: 'POST',
          ruta: ruta,
          token: _token?.call(),
          archivoNombre: nombreArchivo,
          archivoBytes: bytes,
        ),
      );

  @override
  Future<Uint8List> descargar(String ruta, {Map<String, dynamic>? query}) async {
    try {
      final r = await _s.atender(_p('GET', ruta, query: query));
      return r as Uint8List;
    } on ApiException catch (e) {
      if (e.codigo == 401) _alNoAutorizado?.call();
      rethrow;
    }
  }
}
