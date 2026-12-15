import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../features/auth_tenant/domain/entities/rol.dart';
import '../features/auth_tenant/domain/entities/sesion.dart';
import '../features/auth_tenant/presentation/pages/login_page.dart';
import '../features/auth_tenant/presentation/sesion_controller.dart';
import '../features/seguimiento/data/seguimiento_repository.dart';
import '../features/seguimiento/presentation/seguimiento_page.dart';
import '../features/shell/app_shell.dart';
import 'entorno.dart';

/// App completa: login -> menú según el rol.
class HubItacaApp extends StatefulWidget {
  const HubItacaApp({super.key, required this.entorno});

  final Entorno entorno;

  @override
  State<HubItacaApp> createState() => _HubItacaAppState();
}

class _HubItacaAppState extends State<HubItacaApp> {
  final _navegador = GlobalKey<NavigatorState>();
  late final SesionController _sesion = SesionController(widget.entorno.auth);

  /// Servicios de la sesión actual (se crean una vez por inicio de sesión).
  Sesion? _sesionActiva;
  ServiciosSesion? _servicios;

  late final Future<(List<UsuarioDemo>, String?)> _demo = _cargarDemo();

  @override
  void initState() {
    super.initState();
    _sesion.addListener(_alCambiarSesion);
  }

  @override
  void dispose() {
    _sesion.removeListener(_alCambiarSesion);
    _sesion.dispose();
    super.dispose();
  }

  void _alCambiarSesion() {
    final s = _sesion.sesion;
    setState(() {
      if (s == null) {
        // Cierra diálogos abiertos de la sesión anterior (si la hubo: un aviso
        // en el login, como "cuenta activada", no debe cerrar pantallas).
        if (_sesionActiva != null) _navegador.currentState?.popUntil((r) => r.isFirst);
        _sesionActiva = null;
        _servicios = null;
      } else if (_sesionActiva?.usuario.id != s.usuario.id || _servicios == null) {
        _sesionActiva = s;
        _servicios = widget.entorno.serviciosPara(
          s,
          token: () => _sesion.token,
          alNoAutorizado: _sesion.sesionVencida,
        );
      }
    });
  }

  void _abrirSeguimiento() {
    _navegador.currentState?.push(MaterialPageRoute<void>(
      builder: (_) => SeguimientoPage(
        repositorio: widget.entorno.seguimiento,
        modoEjemplo: true,
        codigosDeEjemplo: SeguimientoEnMemoria.codigosDeEjemplo,
      ),
    ));
  }

  /// Usuarios de prueba para el login (solo en modo ejemplo).
  Future<(List<UsuarioDemo>, String?)> _cargarDemo() async {
    final servidor = widget.entorno.servidor;
    if (servidor == null || !widget.entorno.accesoDeEjemplo) return (const <UsuarioDemo>[], null);
    await servidor.preparar();
    String empresa(Object? id) =>
        '${servidor.empresaPorId(id as String?)?['nombre'] ?? ''}';
    final usuarios = [
      for (final u in servidor.usuarios)
        if (u['activo'] == true)
          UsuarioDemo(
            email: '${u['email']}',
            rol: Rol.desdeApi(u['rol'] as String?),
            empresa: empresa(u['tenant_id']),
          ),
    ];
    return (usuarios, servidor.passwordDemo);
  }

  @override
  Widget build(BuildContext context) {
    final sesion = _sesionActiva;
    final servicios = _servicios;
    return MaterialApp(
      navigatorKey: _navegador,
      title: 'HUB Ítaca · Root Crew Code',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.claro(),
      darkTheme: AppTheme.oscuro(),
      themeMode: ThemeMode.light,
      home: sesion != null && servicios != null
          ? AppShell(
              key: ObjectKey(servicios),
              sesion: sesion,
              servicios: servicios,
              modoEjemplo: widget.entorno.modoEjemplo,
              onCerrarSesion: _sesion.cerrarSesion,
            )
          : FutureBuilder(
              future: _demo,
              builder: (context, demo) => LoginPage(
                sesion: _sesion,
                usuariosDemo: demo.data?.$1 ?? const [],
                passwordDemo: demo.data?.$2,
                alSeguirPostulacion: _abrirSeguimiento,
              ),
            ),
    );
  }
}
