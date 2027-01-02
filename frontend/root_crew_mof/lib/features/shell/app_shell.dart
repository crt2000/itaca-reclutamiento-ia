import 'package:flutter/material.dart';

import '../../app/entorno.dart';
import '../../core/layout/breakpoints.dart';
import '../audit/presentation/auditoria_page.dart';
import '../auth_tenant/domain/entities/rol.dart';
import '../auth_tenant/domain/entities/sesion.dart';
import '../auth_tenant/domain/repositories/auth_tenant_repositories.dart';
import '../auth_tenant/presentation/pages/empresas_page.dart';
import '../auth_tenant/presentation/pages/usuarios_page.dart';
import '../candidatos/presentation/candidatos_convocatoria_page.dart';
import '../convocatorias/presentation/convocatorias_page.dart';
import '../org_chart/domain/entities/area.dart';
import '../org_chart/presentation/pages/puestos_page.dart';
import '../org_chart/presentation/permisos_puestos.dart';
import '../org_import_export/presentation/importacion_page.dart';
import '../recruitment/presentation/mis_solicitudes_page.dart';
import '../organigrama/presentation/organigrama_seccion.dart';
import '../solicitudes/presentation/solicitudes_page.dart';
import 'pagina_pendiente.dart';

/// Una opción del menú.
class Destino {
  const Destino({
    required this.modulo,
    required this.etiqueta,
    required this.icono,
    required this.iconoActivo,
    required this.construir,
    this.recargarAlVolver = false,
  });

  final Modulo modulo;
  final String etiqueta;
  final IconData icono;
  final IconData iconoActivo;
  final WidgetBuilder construir;

  /// La sección se vuelve a crear (y a leer de la API) cada vez que se entra
  /// desde otra. Para vistas que muestran lo que cambia en otras secciones
  /// (organigrama, historial) y no tienen estado del usuario que conservar.
  final bool recargarAlVolver;
}

/// Opciones del menú que puede ver [rol], en orden.
List<Destino> destinosPara(Rol rol, ServiciosSesion s, Sesion sesion, {required bool modoEjemplo}) {
  final solicitudes = s.solicitudes;
  final todos = [
    Destino(
      modulo: Modulo.empresas,
      etiqueta: 'Empresas',
      icono: Icons.apartment_outlined,
      iconoActivo: Icons.apartment,
      construir: (_) => EmpresasPage(repositorio: s.empresas, modoEjemplo: modoEjemplo),
    ),
    Destino(
      modulo: Modulo.puestos,
      etiqueta: 'Puestos',
      icono: Icons.badge_outlined,
      iconoActivo: Icons.badge,
      construir: (_) => PuestosPage(
        repositorio: s.orgChart,
        modoEjemplo: s.datosDeEjemplo,
        puedeEditar: puedeEditarPuestos(rol),
      ),
    ),
    Destino(
      modulo: Modulo.organigrama,
      etiqueta: 'Organigrama',
      icono: Icons.account_tree_outlined,
      iconoActivo: Icons.account_tree,
      // Después de importar o editar puestos, el árbol debe mostrar lo nuevo.
      recargarAlVolver: true,
      construir: (_) => OrganigramaSeccion(
        repositorio: s.organigrama,
        sesion: sesion,
        puestos: s.orgChart,
        // S6-N4: solo el gerente solicita personal (y solo si el módulo existe).
        solicitudes: rol == Rol.gerenteUnidad ? solicitudes : null,
        solicitudesDeEjemplo: modoEjemplo || s.solicitudesDeEjemplo,
      ),
    ),
    // El gerente usa "Mis solicitudes" (S6-N3); la bandeja de GDH es solo para GDH.
    if (rol == Rol.gerenteUnidad && solicitudes != null)
      Destino(
        modulo: Modulo.solicitudes,
        etiqueta: 'Solicitudes',
        icono: Icons.person_add_alt,
        iconoActivo: Icons.person_add_alt_1,
        construir: (_) => MisSolicitudesPage(
          solicitudes: solicitudes,
          puestos: s.orgChart,
          modoEjemplo: modoEjemplo || s.solicitudesDeEjemplo,
        ),
      ),
    Destino(
      modulo: Modulo.importacion,
      etiqueta: 'Importar',
      icono: Icons.upload_file_outlined,
      iconoActivo: Icons.upload_file,
      construir: (_) => ImportacionPage(
        repositorio: s.importExport,
        archivos: s.archivos,
        modoEjemplo: s.datosDeEjemplo,
      ),
    ),
    Destino(
      modulo: Modulo.auditoria,
      etiqueta: 'Historial',
      icono: Icons.history_outlined,
      iconoActivo: Icons.history,
      recargarAlVolver: true,
      construir: (_) => AuditoriaPage(repositorio: s.auditoria, modoEjemplo: modoEjemplo),
    ),
    Destino(
      modulo: Modulo.usuarios,
      etiqueta: 'Usuarios',
      icono: Icons.group_outlined,
      iconoActivo: Icons.group,
      construir: (_) => UsuariosPage(
        repositorio: s.usuarios,
        usuarioActual: sesion.usuario,
        cargarUnidades: () async => [
          for (final a in await s.orgChart.listarAreas())
            if (a.esRaiz && a.activo && a.tipo == TipoArea.unidadNegocio)
              UnidadNegocio(id: a.id, nombre: a.nombre),
        ]..sort((x, y) => x.nombre.compareTo(y.nombre)),
        modoEjemplo: modoEjemplo,
      ),
    ),
    if (rol != Rol.gerenteUnidad)
      Destino(
        modulo: Modulo.solicitudes,
        etiqueta: 'Solicitudes',
        icono: Icons.assignment_outlined,
        iconoActivo: Icons.assignment,
        construir: (_) => SolicitudesPage(
          repositorio: s.bandeja,
          puedeRevisar: rol == Rol.analistaGdh,
          modoEjemplo: modoEjemplo,
        ),
      ),
    Destino(
      modulo: Modulo.convocatorias,
      etiqueta: 'Convocatorias',
      icono: Icons.campaign_outlined,
      iconoActivo: Icons.campaign,
      construir: (_) {
        final convocatorias = s.convocatorias;
        if (convocatorias == null) {
          return PaginaPendiente(
            titulo: 'Convocatorias',
            icono: Icons.campaign_outlined,
            mensaje: 'Aquí GDH revisará, editará y publicará las convocatorias que se generan '
                'al aprobar una solicitud.',
            modoEjemplo: modoEjemplo,
          );
        }
        return ConvocatoriasPage(
          repositorio: convocatorias,
          // GDH edita y publica; el gerente solo consulta las de su unidad.
          puedeGestionar: rol == Rol.analistaGdh,
          modoEjemplo: modoEjemplo || s.convocatoriasDeEjemplo,
          // S8-4: solo GDH revisa postulantes (datos personales y puntajes).
          alVerPostulantes: rol == Rol.analistaGdh && s.candidatos != null
              ? (context, c) => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => CandidatosConvocatoriaPage(
                      repositorio: s.candidatos!,
                      convocatoriaId: c.id,
                      puesto: c.puestoNombre,
                      archivos: s.archivos,
                      modoEjemplo: modoEjemplo || s.candidatosDeEjemplo,
                      informes: s.informes,
                    ),
                  ))
              : null,
        );
      },
    ),
    Destino(
      modulo: Modulo.postulacion,
      etiqueta: 'Mi postulación',
      icono: Icons.work_outline,
      iconoActivo: Icons.work,
      construir: (_) => PaginaPendiente(
        titulo: 'Mi postulación',
        icono: Icons.work_outline,
        mensaje: 'Aquí verás tus postulaciones y el avance de cada proceso '
            '(módulo de las siguientes fases).',
        modoEjemplo: modoEjemplo,
      ),
    ),
  ];
  return todos.where((d) => Permisos.puedeVer(rol, d.modulo)).toList();
}

/// Estructura principal después del login.
///  - Escritorio (>= 1000 px): menú lateral extendido con nombres.
///  - Tablet (600–999 px): menú lateral compacto.
///  - Celular (< 600 px): barra inferior con hasta 3 opciones + "Más"/"Cuenta".
/// Cada sección tiene su propia navegación y conserva su estado al cambiar.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.sesion,
    required this.servicios,
    required this.onCerrarSesion,
    this.modoEjemplo = false,
  });

  final Sesion sesion;
  final ServiciosSesion servicios;
  final VoidCallback onCerrarSesion;
  final bool modoEjemplo;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _maxEnBarra = 3;

  late final List<Destino> _destinos = destinosPara(
    widget.sesion.usuario.rol,
    widget.servicios,
    widget.sesion,
    modoEjemplo: widget.modoEjemplo,
  );
  late final List<GlobalKey<NavigatorState>> _navegadores =
      List.generate(_destinos.length, (_) => GlobalKey<NavigatorState>());

  /// Secciones ya abiertas (se construyen la primera vez que se visitan).
  final Set<int> _visitados = {0};
  int _actual = 0;

  void _ir(int i) {
    if (i == _actual) {
      // Tocar la sección activa vuelve a su pantalla inicial.
      _navegadores[i].currentState?.popUntil((r) => r.isFirst);
      return;
    }
    setState(() {
      // Una clave nueva descarta la pantalla anterior: se construye de nuevo con datos frescos.
      if (_destinos[i].recargarAlVolver && _visitados.contains(i)) {
        _navegadores[i] = GlobalKey<NavigatorState>();
      }
      _actual = i;
      _visitados.add(i);
    });
  }

  Future<void> _confirmarCierre() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.logout),
        title: const Text('¿Cerrar sesión?'),
        content: const Text('Tendrás que ingresar tu correo y contraseña de nuevo.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Cerrar sesión')),
        ],
      ),
    );
    if (ok == true) widget.onCerrarSesion();
  }

  Widget _contenido() {
    return IndexedStack(
      index: _actual,
      children: [
        for (var i = 0; i < _destinos.length; i++)
          _visitados.contains(i)
              ? NavigatorPopHandler(
                  onPopWithResult: (_) => _navegadores[i].currentState?.maybePop(),
                  enabled: i == _actual,
                  child: Navigator(
                    key: _navegadores[i],
                    onGenerateRoute: (ajustes) => MaterialPageRoute<void>(
                      settings: ajustes,
                      builder: _destinos[i].construir,
                    ),
                  ),
                )
              : const SizedBox.shrink(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width;
    if (ancho < Breakpoints.movil) return _movil();
    return _conRiel(extendido: ancho >= Breakpoints.escritorio);
  }

  // ------------------------------------------------------------ Escritorio/tablet

  Widget _conRiel({required bool extendido}) {
    final cs = Theme.of(context).colorScheme;
    final usuario = widget.sesion.usuario;
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            extended: extendido,
            minExtendedWidth: 232,
            backgroundColor: cs.surfaceContainerLow,
            labelType: extendido ? NavigationRailLabelType.none : NavigationRailLabelType.all,
            selectedIndex: _actual,
            onDestinationSelected: _ir,
            leading: Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 16),
              child: _Encabezado(
                empresa: widget.sesion.tenantNombre,
                extendido: extendido,
              ),
            ),
            trailing: Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: extendido
                      ? SizedBox(
                          width: 216,
                          child: _TarjetaUsuario(
                            nombre: usuario.nombre,
                            rol: usuario.rol.etiqueta,
                            iniciales: usuario.iniciales,
                            onCerrar: _confirmarCierre,
                          ),
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Tooltip(
                              message: '${usuario.nombre} · ${usuario.rol.etiqueta}',
                              child: CircleAvatar(child: Text(usuario.iniciales)),
                            ),
                            const SizedBox(height: 8),
                            IconButton(
                              tooltip: 'Cerrar sesión',
                              icon: const Icon(Icons.logout),
                              onPressed: _confirmarCierre,
                            ),
                          ],
                        ),
                ),
              ),
            ),
            destinations: [
              for (final d in _destinos)
                NavigationRailDestination(
                  icon: Icon(d.icono),
                  selectedIcon: Icon(d.iconoActivo),
                  label: Text(d.etiqueta),
                ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: _contenido()),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ Celular

  Widget _movil() {
    final hayMas = _destinos.length > _maxEnBarra;
    final enBarra = hayMas ? _destinos.take(_maxEnBarra).toList() : _destinos;
    final seleccion = _actual < enBarra.length ? _actual : enBarra.length;
    return Scaffold(
      body: _contenido(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: seleccion,
        onDestinationSelected: (i) => i < enBarra.length ? _ir(i) : _abrirMas(),
        destinations: [
          for (final d in enBarra)
            NavigationDestination(
              icon: Icon(d.icono),
              selectedIcon: Icon(d.iconoActivo),
              label: d.etiqueta,
            ),
          NavigationDestination(
            icon: Icon(hayMas ? Icons.menu : Icons.account_circle_outlined),
            selectedIcon: Icon(hayMas ? Icons.menu_open : Icons.account_circle),
            label: hayMas ? 'Más' : 'Cuenta',
          ),
        ],
      ),
    );
  }

  Future<void> _abrirMas() async {
    final usuario = widget.sesion.usuario;
    final extra = <int>[for (var i = _maxEnBarra; i < _destinos.length; i++) i];
    final elegido = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: CircleAvatar(child: Text(usuario.iniciales)),
              title: Text(usuario.nombre),
              subtitle: Text('${usuario.rol.etiqueta} · ${widget.sesion.tenantNombre}'),
            ),
            const Divider(),
            for (final i in extra)
              ListTile(
                leading: Icon(i == _actual ? _destinos[i].iconoActivo : _destinos[i].icono),
                title: Text(_destinos[i].etiqueta),
                selected: i == _actual,
                onTap: () => Navigator.pop(c, i),
              ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Cerrar sesión'),
              onTap: () => Navigator.pop(c, 'salir'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (elegido is int) _ir(elegido);
    if (elegido == 'salir') await _confirmarCierre();
  }
}

class _Encabezado extends StatelessWidget {
  const _Encabezado({required this.empresa, required this.extendido});

  final String empresa;
  final bool extendido;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final logo = Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(12)),
      child: Icon(Icons.hub_outlined, color: cs.onPrimary),
    );
    if (!extendido) return Tooltip(message: 'HUB Ítaca · $empresa', child: logo);
    return SizedBox(
      width: 216,
      child: Row(
        children: [
          logo,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('HUB Ítaca',
                    style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                Text(
                  empresa,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaUsuario extends StatelessWidget {
  const _TarjetaUsuario({
    required this.nombre,
    required this.rol,
    required this.iniciales,
    required this.onCerrar,
  });

  final String nombre;
  final String rol;
  final String iniciales;
  final VoidCallback onCerrar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Row(
      children: [
        CircleAvatar(child: Text(iniciales)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(nombre, maxLines: 1, overflow: TextOverflow.ellipsis, style: tema.textTheme.labelLarge),
              Text(rol,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.bodySmall
                      ?.copyWith(color: tema.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
        IconButton(tooltip: 'Cerrar sesión', icon: const Icon(Icons.logout), onPressed: onCerrar),
      ],
    );
  }
}
