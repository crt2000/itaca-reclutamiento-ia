import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/utils/formato.dart';
import '../../../../core/widgets/chip_modo_ejemplo.dart';
import '../../../../core/widgets/dialogo_formulario.dart';
import '../../../org_chart/presentation/widgets/comunes.dart';
import '../../domain/entities/empresa.dart';
import '../../domain/repositories/auth_tenant_repositories.dart';
import '../../domain/validators/validadores.dart';

/// Panel del Superadmin: empresas, su administrador y su licencia.
class EmpresasPage extends StatefulWidget {
  const EmpresasPage({
    super.key,
    required this.repositorio,
    this.modoEjemplo = false,
    this.hoy,
  });

  final EmpresasRepository repositorio;
  final bool modoEjemplo;

  /// Fecha de referencia para el estado de las licencias (pruebas).
  final DateTime? hoy;

  @override
  State<EmpresasPage> createState() => _EmpresasPageState();
}

class _EmpresasPageState extends State<EmpresasPage> {
  final _busqueda = TextEditingController();
  Timer? _espera;
  List<Empresa> _empresas = const [];
  bool _cargando = true;
  String? _error;
  int _solicitud = 0;

  DateTime get _hoy => widget.hoy ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _cargar();
  }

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
      final r = await widget.repositorio.listar(texto: _busqueda.text.trim());
      if (!mounted || n != _solicitud) return;
      setState(() {
        _empresas = r;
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

  void _reemplazar(Empresa e, String mensaje) {
    setState(() {
      final i = _empresas.indexWhere((x) => x.id == e.id);
      _empresas = [..._empresas];
      if (i < 0) {
        _empresas.insert(0, e);
      } else {
        _empresas[i] = e;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mensaje)));
  }

  // ------------------------------------------------------------ Acciones

  Future<void> _nuevaEmpresa() async {
    final nombre = TextEditingController();
    final ruc = TextEditingController();
    final creada = await mostrarDialogoFormulario<Empresa>(
      context,
      titulo: 'Nueva empresa',
      icono: Icons.add_business_outlined,
      textoGuardar: 'Crear empresa',
      descripcion: 'Después podrás asignarle un administrador y registrar su licencia.',
      campos: (_, guardando) => [
        TextFormField(
          controller: nombre,
          enabled: !guardando,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Nombre de la empresa *',
            border: OutlineInputBorder(),
          ),
          validator: (v) => Validadores.nombre(v, que: 'el nombre de la empresa'),
        ),
        TextFormField(
          controller: ruc,
          enabled: !guardando,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(11)],
          decoration: const InputDecoration(
            labelText: 'RUC *',
            helperText: '11 dígitos',
            border: OutlineInputBorder(),
          ),
          validator: Validadores.ruc,
        ),
      ],
      controladores: [nombre, ruc],
      guardar: () => widget.repositorio.crear(NuevaEmpresa(nombre: nombre.text, ruc: ruc.text)),
    );
    if (creada != null && mounted) _reemplazar(creada, 'Empresa "${creada.nombre}" creada.');
  }

  Future<void> _asignarAdmin(Empresa e) async {
    final nombre = TextEditingController();
    final email = TextEditingController();
    final r = await mostrarDialogoFormulario<Empresa>(
      context,
      titulo: 'Asignar administrador',
      icono: Icons.admin_panel_settings_outlined,
      textoGuardar: 'Asignar',
      descripcion: 'Se crea un usuario con el rol Admin de Empresa en "${e.nombre}". '
          'El sistema le enviará su acceso por correo.',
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
      ],
      controladores: [nombre, email],
      guardar: () => widget.repositorio.asignarAdministrador(
        e.id,
        NuevoAdministrador(nombre: nombre.text, email: email.text),
      ),
    );
    if (r != null && mounted) _reemplazar(r, 'Administrador asignado a "${r.nombre}".');
  }

  Future<void> _licencia(Empresa e) async {
    final actual = e.licencia;
    var plan = actual?.plan ?? PlanLicencia.basico;
    final hoy = DateTime(_hoy.year, _hoy.month, _hoy.day);
    var inicio = actual?.inicio ?? hoy;
    var fin = actual?.fin ?? DateTime(hoy.year + 1, hoy.month, hoy.day);
    final maximo = TextEditingController(text: '${actual?.maxUsuarios ?? 10}');

    final r = await mostrarDialogoFormulario<Empresa>(
      context,
      titulo: actual == null ? 'Registrar licencia' : 'Licencia de ${e.nombre}',
      icono: Icons.workspace_premium_outlined,
      textoGuardar: actual == null ? 'Registrar' : 'Guardar cambios',
      descripcion: actual == null
          ? null
          : 'Usuarios activos: ${e.usuariosActivos} de ${actual.maxUsuarios}.',
      campos: (context, guardando) => [
        StatefulBuilder(
          builder: (context, refrescar) {
            Future<void> elegirFecha({required bool esInicio}) async {
              final f = await showDatePicker(
                context: context,
                initialDate: esInicio ? inicio : fin,
                firstDate: DateTime(2020),
                lastDate: DateTime(2100),
              );
              if (f != null) refrescar(() => esInicio ? inicio = f : fin = f);
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CampoDesplegable<PlanLicencia>(
                  etiqueta: 'Plan *',
                  valor: plan,
                  opciones: [
                    for (final p in PlanLicencia.values)
                      DropdownMenuItem(value: p, child: Text(p.etiqueta)),
                  ],
                  onChanged: guardando ? null : (p) => refrescar(() => plan = p ?? plan),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: maximo,
                  enabled: !guardando,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Máximo de usuarios activos *',
                    border: OutlineInputBorder(),
                  ),
                  validator: Validadores.maxUsuarios,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _CampoFecha(
                        etiqueta: 'Inicio *',
                        fecha: inicio,
                        onTap: guardando ? null : () => elegirFecha(esInicio: true),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _CampoFecha(
                        etiqueta: 'Fin *',
                        fecha: fin,
                        error: fin.isAfter(inicio) ? null : 'Debe ser posterior al inicio.',
                        onTap: guardando ? null : () => elegirFecha(esInicio: false),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
      controladores: [maximo],
      guardar: () {
        if (!fin.isAfter(inicio)) {
          throw const ApiException('La fecha de fin debe ser posterior a la de inicio.', codigo: 422);
        }
        return widget.repositorio.registrarLicencia(
          e.id,
          DatosLicencia(plan: plan, maxUsuarios: int.parse(maximo.text), inicio: inicio, fin: fin),
        );
      },
    );
    if (r != null && mounted) _reemplazar(r, 'Licencia de "${r.nombre}" guardada.');
  }

  // ------------------------------------------------------------ Vista

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Empresas'),
        actions: [
          if (widget.modoEjemplo) const ChipModoEjemplo(),
          IconButton(tooltip: 'Recargar', icon: const Icon(Icons.refresh), onPressed: _cargar),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _nuevaEmpresa,
        icon: const Icon(Icons.add),
        label: const Text('Nueva empresa'),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Centrado(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _busqueda,
                onChanged: _alEscribir,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Buscar por nombre o RUC',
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
            ),
          ),
          if (_cargando) const LinearProgressIndicator(minHeight: 2) else const SizedBox(height: 2),
          Expanded(child: _lista()),
        ],
      ),
    );
  }

  Widget _lista() {
    if (_error != null) return ErrorVista(mensaje: _error!, onReintentar: _cargar);
    if (!_cargando && _empresas.isEmpty) {
      return VistaVacia(
        icono: Icons.apartment_outlined,
        mensaje: _busqueda.text.isEmpty
            ? 'Aún no hay empresas. Crea la primera con "Nueva empresa".'
            : 'Ninguna empresa coincide con "${_busqueda.text}".',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      itemCount: _empresas.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        if (i == 0) {
          return _Centrado(
            child: Text(
              plural(_empresas.length, 'empresa'),
              style: Theme.of(context).textTheme.labelLarge,
            ),
          );
        }
        final e = _empresas[i - 1];
        return _Centrado(
          child: _TarjetaEmpresa(
            empresa: e,
            hoy: _hoy,
            onAsignarAdmin: () => _asignarAdmin(e),
            onLicencia: () => _licencia(e),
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

class _TarjetaEmpresa extends StatelessWidget {
  const _TarjetaEmpresa({
    required this.empresa,
    required this.hoy,
    required this.onAsignarAdmin,
    required this.onLicencia,
  });

  final Empresa empresa;
  final DateTime hoy;
  final VoidCallback onAsignarAdmin;
  final VoidCallback onLicencia;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final e = empresa;
    final licencia = e.licencia;
    final admin = e.administrador;
    final suave = tema.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant);

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cs.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: cs.primaryContainer,
                  foregroundColor: cs.onPrimaryContainer,
                  child: const Icon(Icons.apartment),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.nombre, style: tema.textTheme.titleMedium),
                      Text('RUC ${e.ruc}', style: suave),
                    ],
                  ),
                ),
                EstadoLicenciaChip(estado: e.estadoLicencia(hoy)),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),
            _Dato(
              icono: Icons.admin_panel_settings_outlined,
              titulo: 'Administrador',
              valor: admin == null ? 'Sin asignar' : '${admin.nombre} · ${admin.email}',
              vacio: admin == null,
            ),
            const SizedBox(height: 8),
            _Dato(
              icono: Icons.workspace_premium_outlined,
              titulo: 'Licencia',
              valor: licencia == null
                  ? 'Sin registrar'
                  : 'Plan ${licencia.plan.etiqueta} · ${e.usuariosActivos} de '
                      '${licencia.maxUsuarios} usuarios · vence el ${formatearFecha(licencia.fin)}'
                      '${_restante(licencia)}',
              vacio: licencia == null,
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (admin == null)
                  FilledButton.tonalIcon(
                    onPressed: onAsignarAdmin,
                    icon: const Icon(Icons.person_add_alt_1_outlined),
                    label: const Text('Asignar administrador'),
                  )
                else
                  OutlinedButton.icon(
                    onPressed: onAsignarAdmin,
                    icon: const Icon(Icons.person_add_alt_1_outlined),
                    label: const Text('Otro administrador'),
                  ),
                if (licencia == null)
                  FilledButton.tonalIcon(
                    onPressed: onLicencia,
                    icon: const Icon(Icons.add_card_outlined),
                    label: const Text('Registrar licencia'),
                  )
                else
                  OutlinedButton.icon(
                    onPressed: onLicencia,
                    icon: const Icon(Icons.visibility_outlined),
                    label: const Text('Ver licencia'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _restante(Licencia l) {
    final d = l.diasRestantes(hoy);
    if (d < 0) return ' (vencida)';
    if (d <= 30) return d == 0 ? ' (vence hoy)' : ' (en ${plural(d, 'día')})';
    return '';
  }
}

class _Dato extends StatelessWidget {
  const _Dato({required this.icono, required this.titulo, required this.valor, this.vacio = false});

  final IconData icono;
  final String titulo;
  final String valor;
  final bool vacio;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icono, size: 20, color: cs.onSurfaceVariant),
        const SizedBox(width: 8),
        SizedBox(width: 110, child: Text(titulo, style: tema.textTheme.labelLarge)),
        Expanded(
          child: Text(
            valor,
            style: vacio
                ? TextStyle(fontStyle: FontStyle.italic, color: cs.outline)
                : tema.textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}

class EstadoLicenciaChip extends StatelessWidget {
  const EstadoLicenciaChip({super.key, required this.estado});

  final EstadoLicencia estado;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (texto, fondo, color) = switch (estado) {
      EstadoLicencia.vigente => ('Vigente', cs.primaryContainer, cs.onPrimaryContainer),
      EstadoLicencia.porVencer => ('Por vencer', cs.tertiaryContainer, cs.onTertiaryContainer),
      EstadoLicencia.vencida => ('Vencida', cs.errorContainer, cs.onErrorContainer),
      EstadoLicencia.sinLicencia => ('Sin licencia', cs.surfaceContainerHighest, cs.onSurfaceVariant),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(20)),
      child: Text(texto, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color)),
    );
  }
}

class _CampoFecha extends StatelessWidget {
  const _CampoFecha({required this.etiqueta, required this.fecha, this.onTap, this.error});

  final String etiqueta;
  final DateTime fecha;
  final VoidCallback? onTap;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: etiqueta,
          errorText: error,
          errorMaxLines: 2,
          border: const OutlineInputBorder(),
          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        child: Text(formatearFecha(fecha)),
      ),
    );
  }
}
