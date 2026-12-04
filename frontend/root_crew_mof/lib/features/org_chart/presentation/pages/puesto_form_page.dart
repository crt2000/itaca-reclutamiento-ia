import 'package:flutter/material.dart';

import '../../../../core/layout/breakpoints.dart';
import '../../domain/entities/area.dart';
import '../../domain/entities/ficha_mof.dart';
import '../../domain/entities/proceso.dart';
import '../../domain/entities/puesto.dart';
import '../../domain/errors/org_exception.dart';
import '../../domain/repositories/org_chart_repository.dart';
import '../../domain/validators/puesto_validator.dart';
import '../widgets/campo_lista_dinamica.dart';
import '../widgets/comunes.dart';

class PuestoFormPage extends StatefulWidget {
  const PuestoFormPage({
    super.key,
    required this.repositorio,
    this.puestoId,
    this.areaInicialId,
  });

  final OrgChartRepository repositorio;
  final int? puestoId;

  final int? areaInicialId;

  @override
  State<PuestoFormPage> createState() => _PuestoFormPageState();
}

class _PuestoFormPageState extends State<PuestoFormPage> {
  bool _cargando = true;
  String? _errorCarga;
  bool _guardando = false;
  String? _errorServidor;
  bool _intentoGuardar = false;
  Map<String, String> _errores = const {};

  ArbolAreas _arbol = ArbolAreas(const []);
  List<Proceso> _procesos = const [];
  List<PuestoResumen> _puestos = const [];

  final _nombre = TextEditingController();
  final _codigo = TextEditingController();
  final _mision = TextEditingController();
  final _funciones = ListaEditableController();
  final _responsabilidades = ListaEditableController();
  final _competencias = ListaEditableController();
  final _requisitosMinimos = ListaEditableController();
  final _requisitosDeseables = ListaEditableController();

  int? _areaId;
  int? _reportaA;
  EstadoPuesto _estado = EstadoPuesto.activo;
  final Map<int, RolProceso> _vinculos = {};

  bool get _esEdicion => widget.puestoId != null;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _nombre.dispose();
    _codigo.dispose();
    _mision.dispose();
    _funciones.dispose();
    _responsabilidades.dispose();
    _competencias.dispose();
    _requisitosMinimos.dispose();
    _requisitosDeseables.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------- Datos

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _errorCarga = null;
    });
    try {
      final repo = widget.repositorio;
      final r = await Future.wait<Object>([
        repo.listarAreas(),
        repo.listarProcesos(),
        repo.listarTodosLosPuestos(),
        if (_esEdicion) repo.obtenerPuesto(widget.puestoId!),
      ]);
      if (!mounted) return;
      setState(() {
        _arbol = ArbolAreas(r[0] as List<Area>);
        _procesos = r[1] as List<Proceso>;
        _puestos = r[2] as List<PuestoResumen>;
        if (_esEdicion) {
          _rellenar(r[3] as PuestoDetalle);
        } else {
          final inicial = widget.areaInicialId;
          _areaId = _arbol.porId(inicial) != null ? inicial : null;
          _funciones.agregar();
        }
        _cargando = false;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _errorCarga = mensajeDeError(e);
        _cargando = false;
      });
    }
  }

  void _rellenar(PuestoDetalle p) {
    _nombre.text = p.nombre;
    _codigo.text = p.codigo;
    _areaId = p.areaId;
    _reportaA = p.reportaAPuestoId;
    _estado = p.estado;
    final mof = p.mof ?? const FichaMof();
    _mision.text = mof.mision ?? '';
    _funciones.reemplazar(mof.funcionesPrincipales);
    if (mof.funcionesPrincipales.isEmpty) _funciones.agregar();
    _responsabilidades.reemplazar(mof.responsabilidades);
    _competencias.reemplazar(mof.competenciasBlandas);
    _requisitosMinimos.reemplazar(mof.requisitosMinimos);
    _requisitosDeseables.reemplazar(mof.requisitosDeseables);
    _vinculos
      ..clear()
      ..addEntries(p.procesos.map((v) => MapEntry(v.procesoId, v.rol)));
  }

  PuestoInput _entrada() {
    final codigo = _codigo.text.trim();
    final mision = _mision.text.trim();
    return PuestoInput(
      nombre: _nombre.text,
      codigo: codigo.isEmpty ? null : codigo,
      areaId: _areaId,
      reportaAPuestoId: _reportaA,
      estado: _estado,
      mof: FichaMof(
        mision: mision.isEmpty ? null : mision,
        funcionesPrincipales: _funciones.valores,
        responsabilidades: _responsabilidades.valores,
        competenciasBlandas: _competencias.valores,
        requisitosMinimos: _requisitosMinimos.valores,
        requisitosDeseables: _requisitosDeseables.valores,
      ),
      procesos: [
        for (final e in _vinculos.entries)
          VinculoProceso(procesoId: e.key, rol: e.value),
      ],
    );
  }

  Set<int> get _subordinados =>
      _esEdicion ? subordinadosDe(widget.puestoId!, _puestos) : const {};

  Map<String, String> _validar() => validarPuesto(
        _entrada(),
        puestoId: widget.puestoId,
        subordinados: _subordinados,
      );


  void _revalidar() {
    if (_intentoGuardar) setState(() => _errores = _validar());
  }

  Future<void> _guardar() async {
    final errores = _validar();
    setState(() {
      _intentoGuardar = true;
      _errores = errores;
      _errorServidor = null;
    });
    if (errores.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Revisa los campos marcados en rojo.')),
      );
      return;
    }
    setState(() => _guardando = true);
    try {
      final entrada = _entrada();
      final resultado = _esEdicion
          ? await widget.repositorio.actualizarPuesto(widget.puestoId!, entrada)
          : await widget.repositorio.crearPuesto(entrada);
      if (!mounted) return;
      Navigator.of(context).pop(resultado);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _errorServidor = mensajeDeError(e);
      });
    }
  }

  // ------------------------------------------------------------ Pantalla

  @override
  Widget build(BuildContext context) {
    final Widget cuerpo;
    if (_cargando) {
      cuerpo = const Center(child: CircularProgressIndicator());
    } else if (_errorCarga != null) {
      cuerpo = ErrorVista(mensaje: _errorCarga!, onReintentar: _cargar);
    } else {
      cuerpo = LayoutBuilder(
        builder: (context, restricciones) {
          final ancho = restricciones.maxWidth >= Breakpoints.escritorio;
          final generales = _seccionGenerales();
          final mision = _seccionMision();
          final procesos = _seccionProcesos();
          final funciones = _seccionFunciones();
          final responsabilidades = _seccionResponsabilidades();
          final competencias = _seccionCompetencias();
          final requisitos = _seccionRequisitos();
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: ListView(
                padding: EdgeInsets.all(ancho ? 24 : 12),
                children: [
                  if (_errorServidor != null) ...[
                    _BannerError(mensaje: _errorServidor!),
                    const SizedBox(height: 12),
                  ],
                  if (ancho)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: ColumnaEspaciada(
                            espacio: 16,
                            children: [generales, mision, procesos],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: ColumnaEspaciada(
                            espacio: 16,
                            children: [
                              funciones,
                              responsabilidades,
                              competencias,
                              requisitos,
                            ],
                          ),
                        ),
                      ],
                    )
                  else
                    ColumnaEspaciada(
                      children: [
                        generales,
                        mision,
                        funciones,
                        responsabilidades,
                        competencias,
                        requisitos,
                        procesos,
                      ],
                    ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          );
        },
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_esEdicion ? 'Editar perfil de puesto' : 'Nuevo perfil de puesto'),
      ),
      body: cuerpo,
      bottomNavigationBar: (_cargando || _errorCarga != null) ? null : _barraAcciones(),
    );
  }

  Widget _barraAcciones() {
    final cs = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(top: BorderSide(color: cs.outlineVariant)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: 12,
            runSpacing: 8,
            children: [
              TextButton(
                onPressed: _guardando ? null : () => Navigator.of(context).pop(),
                child: const Text('Cancelar'),
              ),
              FilledButton.icon(
                onPressed: _guardando ? null : _guardar,
                icon: _guardando
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(_esEdicion ? 'Guardar cambios' : 'Crear puesto'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _decoracion(String etiqueta, {String? hint, String? ayuda, String? error}) =>
      InputDecoration(
        labelText: etiqueta,
        hintText: hint,
        helperText: ayuda,
        helperMaxLines: 2,
        errorText: error,
        border: const OutlineInputBorder(),
        isDense: true,
      );

  Widget _seccionGenerales() {
    final areas = _arbol.enOrdenDeArbol();
    final areaValida = areas.any((a) => a.id == _areaId) ? _areaId : null;

    final excluidos = {
      if (widget.puestoId != null) widget.puestoId!,
      ..._subordinados,
    };
    final jefes = _puestos.where((p) => !excluidos.contains(p.id)).toList()
      ..sort((a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()));
    final jefeValido = jefes.any((p) => p.id == _reportaA) ? _reportaA : null;

    return SeccionCard(
      titulo: 'Datos generales',
      icono: Icons.badge_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _nombre,
            maxLength: 150,
            textCapitalization: TextCapitalization.sentences,
            decoration: _decoracion(
              'Nombre del puesto *',
              hint: 'Ej. Jefe de Selección',
              error: _errores[CampoPuesto.nombre],
            ),
            onChanged: (_) => _revalidar(),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: _codigo,
            maxLength: 30,
            decoration: _decoracion(
              'Código',
              hint: 'Opcional',
              ayuda: _esEdicion ? null : 'Si lo dejas vacío se genera solo (P0001, P0002…).',
              error: _errores[CampoPuesto.codigo],
            ),
            onChanged: (_) => _revalidar(),
          ),
          const SizedBox(height: 8),
          CampoDesplegable<int>(
            etiqueta: 'Área o unidad de negocio *',
            valor: areaValida,
            error: _errores[CampoPuesto.area],
            opciones: [
              for (final a in areas)
                DropdownMenuItem<int>(
                  value: a.id,
                  child: Padding(
                    padding: EdgeInsets.only(left: 16.0 * _arbol.profundidad(a.id)),
                    child: Text(a.nombre, overflow: TextOverflow.ellipsis),
                  ),
                ),
            ],
            selectedItemBuilder: (context) => [
              for (final a in areas)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(_arbol.ruta(a.id), overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) {
              setState(() => _areaId = v);
              _revalidar();
            },
          ),
          const SizedBox(height: 16),
          CampoDesplegable<int>(
            etiqueta: 'Reporta a',
            valor: jefeValido,
            error: _errores[CampoPuesto.reportaA],
            textoVacio: 'Ninguno (puesto de mayor jerarquía)',
            opciones: [
              const DropdownMenuItem<int>(
                value: null,
                child: Text('Ninguno (puesto de mayor jerarquía)'),
              ),
              for (final p in jefes)
                DropdownMenuItem<int>(
                  value: p.id,
                  child: Text(
                    '${p.nombre} · ${p.areaNombre}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) {
              setState(() => _reportaA = v);
              _revalidar();
            },
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Puesto activo'),
            subtitle: Text('Estado: ${_estado.etiqueta}'),
            value: _estado == EstadoPuesto.activo,
            onChanged: (v) => setState(
              () => _estado = v ? EstadoPuesto.activo : EstadoPuesto.inactivo,
            ),
          ),
        ],
      ),
    );
  }

  Widget _seccionMision() => SeccionCard(
        titulo: 'Misión del puesto',
        icono: Icons.flag_outlined,
        child: TextField(
          controller: _mision,
          minLines: 3,
          maxLines: 6,
          maxLength: 2000,
          textCapitalization: TextCapitalization.sentences,
          decoration: _decoracion(
            'Misión u objetivo',
            hint: '¿Para qué existe este puesto?',
            error: _errores[CampoPuesto.mision],
          ),
          onChanged: (_) => _revalidar(),
        ),
      );

  Widget _seccionFunciones() => SeccionCard(
        titulo: 'Funciones principales',
        icono: Icons.checklist,
        requerido: true,
        child: CampoListaDinamica(
          controller: _funciones,
          textoAgregar: 'Agregar función',
          hint: 'Ej. Conformar la terna de candidatos',
          errorText: _errores[CampoPuesto.funciones],
          onChanged: _revalidar,
        ),
      );

  Widget _seccionResponsabilidades() => SeccionCard(
        titulo: 'Responsabilidades',
        icono: Icons.assignment_turned_in_outlined,
        child: CampoListaDinamica(
          controller: _responsabilidades,
          textoAgregar: 'Agregar responsabilidad',
          hint: 'Ej. Plazos de cobertura de plazas',
          errorText: _errores[CampoPuesto.responsabilidades],
          onChanged: _revalidar,
        ),
      );

  Widget _seccionCompetencias() => SeccionCard(
        titulo: 'Competencias blandas',
        icono: Icons.psychology_outlined,
        child: CampoListaDinamica(
          controller: _competencias,
          textoAgregar: 'Agregar competencia',
          hint: 'Ej. Liderazgo',
          errorText: _errores[CampoPuesto.competencias],
          onChanged: _revalidar,
        ),
      );

  Widget _seccionRequisitos() {
    final estilo = Theme.of(context).textTheme.labelLarge;
    return SeccionCard(
      titulo: 'Requisitos técnicos',
      icono: Icons.school_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Mínimos', style: estilo),
          const SizedBox(height: 8),
          CampoListaDinamica(
            controller: _requisitosMinimos,
            textoAgregar: 'Agregar requisito mínimo',
            hint: 'Ej. Titulado en Psicología',
            errorText: _errores[CampoPuesto.requisitosMinimos],
            onChanged: _revalidar,
          ),
          const Divider(height: 24),
          Text('Deseables', style: estilo),
          const SizedBox(height: 8),
          CampoListaDinamica(
            controller: _requisitosDeseables,
            textoAgregar: 'Agregar requisito deseable',
            hint: 'Ej. Diplomado en Gestión del Talento',
            errorText: _errores[CampoPuesto.requisitosDeseables],
            onChanged: _revalidar,
          ),
        ],
      ),
    );
  }

  Widget _seccionProcesos() {
    final tema = Theme.of(context);
    return SeccionCard(
      titulo: 'Procesos MAPRO',
      icono: Icons.account_tree_outlined,
      subtitulo: 'Marca los procesos en los que interviene el puesto y su rol.',
      child: _procesos.isEmpty
          ? const TextoSinRegistrar(texto: 'No hay procesos registrados.')
          : Column(
              children: [
                for (final p in _procesos)
                  Row(
                    children: [
                      Checkbox(
                        value: _vinculos.containsKey(p.id),
                        onChanged: (marcado) => setState(() {
                          if (marcado == true) {
                            _vinculos[p.id] = RolProceso.participa;
                          } else {
                            _vinculos.remove(p.id);
                          }
                        }),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.nombre),
                            Text(
                              p.codigo,
                              style: tema.textTheme.bodySmall?.copyWith(
                                color: tema.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_vinculos[p.id] != null)
                        DropdownButton<RolProceso>(
                          value: _vinculos[p.id],
                          isDense: true,
                          underline: const SizedBox.shrink(),
                          items: [
                            for (final r in RolProceso.values)
                              DropdownMenuItem(value: r, child: Text(r.etiqueta)),
                          ],
                          onChanged: (r) {
                            if (r != null) setState(() => _vinculos[p.id] = r);
                          },
                        ),
                    ],
                  ),
              ],
            ),
    );
  }
}

class _BannerError extends StatelessWidget {
  const _BannerError({required this.mensaje});

  final String mensaje;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: cs.onErrorContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'No se pudo guardar: $mensaje',
              style: TextStyle(color: cs.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}
