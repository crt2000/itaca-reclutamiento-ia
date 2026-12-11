import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/layout/breakpoints.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/utils/formato.dart';
import '../../../../core/widgets/chip_modo_ejemplo.dart';
import '../../../../core/widgets/dialogo_formulario.dart';
import '../../../org_chart/presentation/widgets/comunes.dart';
import '../../domain/entities/rol.dart';
import '../../domain/entities/usuario.dart';
import '../../domain/repositories/auth_tenant_repositories.dart';
import '../../domain/validators/validadores.dart';

/// Usuarios de la empresa: crear, asignar rol, unidad del gerente y
/// activar/desactivar.
class UsuariosPage extends StatefulWidget {
  const UsuariosPage({
    super.key,
    required this.repositorio,
    required this.usuarioActual,
    this.cargarUnidades,
    this.modoEjemplo = false,
  });

  final UsuariosRepository repositorio;
  final Usuario usuarioActual;

  /// Unidades de negocio que se pueden asignar a un Gerente de Unidad.
  final Future<List<UnidadNegocio>> Function()? cargarUnidades;
  final bool modoEjemplo;

  @override
  State<UsuariosPage> createState() => _UsuariosPageState();
}

class _UsuariosPageState extends State<UsuariosPage> {
  final _busqueda = TextEditingController();
  Timer? _espera;
  List<Usuario> _usuarios = const [];
  Rol? _filtroRol;
  bool _cargando = true;
  String? _error;
  int _solicitud = 0;

  /// Usuarios con un cambio en curso (se bloquea su fila).
  final Set<String> _guardando = {};

  /// Unidades de negocio (vacío si aún no hay organigrama o no cargaron).
  List<UnidadNegocio> _unidades = const [];

  List<Rol> get _asignables => Permisos.rolesAsignables(widget.usuarioActual.rol);

  @override
  void initState() {
    super.initState();
    _cargar();
    _cargarUnidades();
  }

  Future<void> _cargarUnidades() async {
    final cargar = widget.cargarUnidades;
    if (cargar == null) return;
    try {
      final unidades = await cargar();
      if (mounted) setState(() => _unidades = unidades);
    } on Object {
      // Sin unidades se puede seguir: el gerente se crea y la unidad se asigna luego.
    }
  }

  String? _nombreUnidad(int? id) =>
      id == null ? null : _unidades.where((x) => x.id == id).firstOrNull?.nombre;

  Widget _campoUnidad({
    required int? valor,
    required ValueChanged<int?>? onChanged,
  }) =>
      CampoDesplegable<int?>(
        etiqueta: 'Unidad que valida',
        valor: valor,
        textoVacio: 'Sin asignar',
        opciones: [
          const DropdownMenuItem<int?>(value: null, child: Text('Sin asignar')),
          for (final x in _unidades) DropdownMenuItem<int?>(value: x.id, child: Text(x.nombre)),
        ],
        onChanged: onChanged,
      );

  @override
  void dispose() {
    _espera?.cancel();
    _busqueda.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    final n = ++_solicitud;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final r = await widget.repositorio.listar(texto: _busqueda.text.trim(), rol: _filtroRol);
      if (!mounted || n != _solicitud) return;
      setState(() {
        _usuarios = r;
        _cargando = false;
      });
    } on Object catch (e) {
      if (!mounted || n != _solicitud) return;
      setState(() {
        _error = mensajeParaUsuario(e);
        _cargando = false;
      });
    }
  }

  void _alEscribir(String _) {
    setState(() {});
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 350), _cargar);
  }

  void _avisar(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  void _reemplazar(Usuario u) {
    setState(() {
      final i = _usuarios.indexWhere((x) => x.id == u.id);
      _usuarios = [..._usuarios];
      if (i < 0) {
        _usuarios.insert(0, u);
      } else {
        _usuarios[i] = u;
      }
    });
  }

  Future<bool> _confirmar(String titulo, String texto, String accion, {bool peligro = false}) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(
            style: peligro
                ? FilledButton.styleFrom(
                    backgroundColor: Theme.of(c).colorScheme.error,
                    foregroundColor: Theme.of(c).colorScheme.onError,
                  )
                : null,
            onPressed: () => Navigator.pop(c, true),
            child: Text(accion),
          ),
        ],
      ),
    );
    return r == true;
  }

  Future<void> _ejecutar(Usuario u, Future<Usuario> Function() accion, String exito) async {
    setState(() => _guardando.add(u.id));
    try {
      final r = await accion();
      if (!mounted) return;
      _reemplazar(r);
      _avisar(exito);
    } on Object catch (e) {
      if (mounted) _avisar(mensajeParaUsuario(e));
    } finally {
      if (mounted) setState(() => _guardando.remove(u.id));
    }
  }

  // ------------------------------------------------------------ Acciones

  Future<void> _nuevo() async {
    final nombre = TextEditingController();
    final email = TextEditingController();
    var rol = _asignables.contains(Rol.analistaGdh) ? Rol.analistaGdh : _asignables.first;
    int? unidad;
    final creado = await mostrarDialogoFormulario<Usuario>(
      context,
      titulo: 'Nuevo usuario',
      icono: Icons.person_add_alt_1_outlined,
      textoGuardar: 'Crear usuario',
      descripcion: 'El sistema le enviará su acceso por correo.',
      campos: (_, guardando) => [
        TextFormField(
          controller: nombre,
          enabled: !guardando,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Nombre completo *', border: OutlineInputBorder()),
          validator: Validadores.nombre,
        ),
        TextFormField(
          controller: email,
          enabled: !guardando,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: const InputDecoration(labelText: 'Correo *', border: OutlineInputBorder()),
          validator: Validadores.email,
        ),
        StatefulBuilder(
          builder: (_, refrescar) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CampoDesplegable<Rol>(
                etiqueta: 'Rol *',
                valor: rol,
                opciones: [
                  for (final r in _asignables) DropdownMenuItem(value: r, child: Text(r.etiqueta)),
                ],
                onChanged: guardando ? null : (r) => refrescar(() => rol = r ?? rol),
              ),
              const SizedBox(height: 6),
              Text(
                rol.descripcion,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              if (rol == Rol.gerenteUnidad) ...[
                const SizedBox(height: 16),
                _campoUnidad(
                  valor: unidad,
                  onChanged: guardando ? null : (v) => refrescar(() => unidad = v),
                ),
                const SizedBox(height: 6),
                Text(
                  _unidades.isEmpty
                      ? 'Aún no hay unidades de negocio en el organigrama. Puedes asignarla después.'
                      : 'Ve los puestos de toda la empresa, pero solo valida el organigrama de esta unidad.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ],
          ),
        ),
      ],
      controladores: [nombre, email],
      guardar: () => widget.repositorio.crear(
        NuevoUsuario(
          nombre: nombre.text,
          email: email.text,
          rol: rol,
          unidadId: rol == Rol.gerenteUnidad ? unidad : null,
        ),
      ),
    );
    if (creado == null || !mounted) return;
    _reemplazar(creado);
    _avisar('Invitación enviada a ${creado.email}. Debe activar su cuenta con el código del correo.');
  }

  Future<void> _asignarUnidad(Usuario u) async {
    var unidad = u.unidadId;
    final actualizado = await mostrarDialogoFormulario<Usuario>(
      context,
      titulo: 'Unidad de ${u.nombre}',
      icono: Icons.account_tree_outlined,
      textoGuardar: 'Guardar',
      descripcion: 'El gerente ve los puestos de toda la empresa, '
          'pero solo valida el organigrama de su unidad.',
      campos: (_, guardando) => [
        StatefulBuilder(
          builder: (_, refrescar) => _campoUnidad(
            valor: unidad,
            onChanged: guardando ? null : (v) => refrescar(() => unidad = v),
          ),
        ),
      ],
      guardar: () => widget.repositorio.asignarUnidad(u.id, unidad),
    );
    if (actualizado == null || !mounted) return;
    _reemplazar(actualizado);
    final nombre = _nombreUnidad(actualizado.unidadId);
    _avisar(nombre == null
        ? '${u.nombre} quedó sin unidad: no podrá validar el organigrama.'
        : '${u.nombre} ahora valida $nombre.');
  }

  Future<void> _cambiarRol(Usuario u, Rol rol) async {
    if (rol == u.rol) return;
    final ok = await _confirmar(
      '¿Cambiar el rol?',
      '${u.nombre} pasará de ${u.rol.etiqueta} a ${rol.etiqueta}. '
          'Desde su próximo ingreso verá solo las opciones de ese rol.',
      'Cambiar rol',
    );
    if (!ok) return;
    await _ejecutar(
      u,
      () => widget.repositorio.cambiarRol(u.id, rol),
      'Ahora ${u.nombre} es ${rol.etiqueta}.',
    );
  }

  Future<void> _cambiarEstado(Usuario u, bool activo) async {
    if (!activo) {
      final ok = await _confirmar(
        '¿Desactivar a ${u.nombre}?',
        'No podrá iniciar sesión y se cerrarán sus sesiones abiertas. '
            'Puedes volver a activarlo cuando quieras.',
        'Desactivar',
        peligro: true,
      );
      if (!ok) return;
    }
    await _ejecutar(
      u,
      () => widget.repositorio.cambiarEstado(u.id, activo: activo),
      activo ? '${u.nombre} fue activado.' : '${u.nombre} fue desactivado.',
    );
  }

  // ------------------------------------------------------------ Vista

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Usuarios y roles'),
        actions: [
          if (widget.modoEjemplo) const ChipModoEjemplo(),
          IconButton(tooltip: 'Recargar', icon: const Icon(Icons.refresh), onPressed: _cargar),
        ],
      ),
      floatingActionButton: _asignables.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _nuevo,
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Nuevo usuario'),
            ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _filtros(),
          if (_cargando) const LinearProgressIndicator(minHeight: 2) else const SizedBox(height: 2),
          Expanded(child: _lista()),
        ],
      ),
    );
  }

  Widget _filtros() {
    final roles = Rol.values.where((r) => r != Rol.superadmin);
    return _Centrado(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _busqueda,
              onChanged: _alEscribir,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Buscar por nombre o correo',
                border: const OutlineInputBorder(),
                isDense: true,
                suffixIcon: _busqueda.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Limpiar',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _busqueda.clear();
                          _alEscribir('');
                        },
                      ),
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final r in [null, ...roles])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(r?.etiqueta ?? 'Todos'),
                        selected: _filtroRol == r,
                        onSelected: (_) {
                          setState(() => _filtroRol = r);
                          _cargar();
                        },
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lista() {
    if (_error != null) return ErrorVista(mensaje: _error!, onReintentar: _cargar);
    if (!_cargando && _usuarios.isEmpty) {
      return const VistaVacia(
        icono: Icons.group_outlined,
        mensaje: 'No hay usuarios con estos filtros.',
      );
    }
    final activos = _usuarios.where((u) => u.activo).length;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      itemCount: _usuarios.length + 1,
      itemBuilder: (_, i) {
        if (i == 0) {
          return _Centrado(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '${plural(_usuarios.length, 'usuario')} · ${plural(activos, 'activo')}',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
          );
        }
        final u = _usuarios[i - 1];
        return _Centrado(
          child: _FilaUsuario(
            usuario: u,
            esUnoMismo: u.id == widget.usuarioActual.id,
            guardando: _guardando.contains(u.id),
            rolesAsignables: _asignables,
            nombreUnidad: _nombreUnidad(u.unidadId),
            onRol: (r) => _cambiarRol(u, r),
            onActivo: (a) => _cambiarEstado(u, a),
            onUnidad: () => _asignarUnidad(u),
          ),
        );
      },
    );
  }
}

class _Centrado extends StatelessWidget {
  const _Centrado({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 880), child: child),
      );
}

class _FilaUsuario extends StatelessWidget {
  const _FilaUsuario({
    required this.usuario,
    required this.esUnoMismo,
    required this.guardando,
    required this.rolesAsignables,
    required this.onRol,
    required this.onActivo,
    required this.onUnidad,
    this.nombreUnidad,
  });

  final Usuario usuario;
  final bool esUnoMismo;
  final bool guardando;
  final List<Rol> rolesAsignables;
  final ValueChanged<Rol> onRol;
  final ValueChanged<bool> onActivo;
  final VoidCallback onUnidad;

  /// Nombre de la unidad del gerente (null si no tiene o no se conoce).
  final String? nombreUnidad;

  Widget _unidad(ThemeData tema, ColorScheme cs) {
    final sinUnidad = usuario.unidadId == null;
    final texto = sinUnidad
        ? 'Sin unidad: no podrá validar'
        : (nombreUnidad ?? 'Unidad asignada');
    final color = sinUnidad ? cs.error : cs.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Tooltip(
        message: 'Asignar la unidad que valida',
        child: InkWell(
          onTap: guardando ? null : onUnidad,
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(sinUnidad ? Icons.warning_amber_rounded : Icons.account_tree_outlined,
                    size: 14, color: color),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(texto,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.labelSmall?.copyWith(color: color)),
                ),
                Icon(Icons.edit_outlined, size: 14, color: cs.outline),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final u = usuario;
    final bloqueado = esUnoMismo || guardando;
    final movil = MediaQuery.sizeOf(context).width < Breakpoints.movil;

    final rol = Tooltip(
      message: esUnoMismo ? 'No puedes cambiar tu propio rol' : 'Cambiar rol',
      child: PopupMenuButton<Rol>(
        enabled: !bloqueado && rolesAsignables.isNotEmpty,
        initialValue: u.rol,
        onSelected: onRol,
        itemBuilder: (_) => [
          for (final r in rolesAsignables)
            PopupMenuItem(
              value: r,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(r.etiqueta),
                subtitle: Text(r.descripcion),
              ),
            ),
        ],
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
          decoration: BoxDecoration(
            border: Border.all(color: cs.outlineVariant),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.shield_outlined, size: 16, color: cs.primary),
              const SizedBox(width: 6),
              Flexible(
                child: Text(u.rol.etiqueta,
                    overflow: TextOverflow.ellipsis, style: tema.textTheme.labelLarge),
              ),
              Icon(Icons.arrow_drop_down, size: 20, color: bloqueado ? cs.outlineVariant : null),
            ],
          ),
        ),
      ),
    );

    final estado = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (guardando)
          const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
        else
          Text(u.activo ? 'Activo' : 'Inactivo',
              style: tema.textTheme.labelMedium?.copyWith(
                color: u.activo ? cs.primary : cs.outline,
              )),
        const SizedBox(width: 4),
        Tooltip(
          message: esUnoMismo
              ? 'No puedes desactivar tu propio usuario'
              : (u.activo ? 'Desactivar' : 'Activar'),
          child: Switch(
            value: u.activo,
            onChanged: bloqueado ? null : onActivo,
          ),
        ),
      ],
    );

    final datos = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(u.nombre,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.titleSmall?.copyWith(
                    color: u.activo ? null : cs.outline,
                  )),
            ),
            if (esUnoMismo) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: cs.secondaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('Tú', style: tema.textTheme.labelSmall),
              ),
            ],
          ],
        ),
        Text(u.email,
            overflow: TextOverflow.ellipsis,
            style: tema.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        if (u.rol == Rol.gerenteUnidad) _unidad(tema, cs),
      ],
    );

    final avatar = CircleAvatar(
      backgroundColor: u.activo ? cs.primaryContainer : cs.surfaceContainerHighest,
      foregroundColor: u.activo ? cs.onPrimaryContainer : cs.outline,
      child: Text(u.iniciales),
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cs.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: movil
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [avatar, const SizedBox(width: 12), Expanded(child: datos)]),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [Flexible(child: rol), estado],
                  ),
                ],
              )
            : Row(
                children: [
                  avatar,
                  const SizedBox(width: 12),
                  Expanded(child: datos),
                  const SizedBox(width: 12),
                  rol,
                  const SizedBox(width: 16),
                  estado,
                ],
              ),
      ),
    );
  }
}
