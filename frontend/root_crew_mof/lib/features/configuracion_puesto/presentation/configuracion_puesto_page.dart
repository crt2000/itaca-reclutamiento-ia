import 'package:flutter/material.dart';

import '../../../core/widgets/aviso.dart';
import '../../../core/widgets/chip_modo_ejemplo.dart';
import '../data/configuracion_puesto_repository.dart';
import '../data/puestos_mof_source.dart';
import '../domain/configuracion_puesto.dart';

/// Pantalla para GDH: configura preguntas específicas del puesto y el peso
/// de cada requisito deseable del MOF para la selección.
class ConfiguracionPuestoPage extends StatefulWidget {
  const ConfiguracionPuestoPage({
    super.key,
    required this.puestosSource,
    required this.repositorio,
    this.puestoInicialId,
    this.modoEjemplo = false,
  });

  final PuestosMofSource puestosSource;
  final ConfiguracionPuestoRepository repositorio;
  final int? puestoInicialId;
  final bool modoEjemplo;

  @override
  State<ConfiguracionPuestoPage> createState() => _ConfiguracionPuestoPageState();
}

class _ConfiguracionPuestoPageState extends State<ConfiguracionPuestoPage> {
  List<PuestoParaConfigurar> _puestos = const [];
  int? _puestoId;
  ConfiguracionPuesto? _config;
  bool _cargandoPuestos = true;
  bool _cargandoDetalle = false;
  bool _guardando = false;
  bool _hayCambios = false;
  String? _error;
  String? _mensajeExito;
  int _contadorPreguntas = 1;

  @override
  void initState() {
    super.initState();
    _cargarPuestos();
  }

  Future<void> _cargarPuestos() async {
    setState(() {
      _cargandoPuestos = true;
      _error = null;
      _mensajeExito = null;
    });
    try {
      final lista = await widget.puestosSource.listarPuestosActivos();
      if (!mounted) return;
      if (lista.isEmpty) {
        setState(() {
          _puestos = const [];
          _puestoId = null;
          _config = null;
          _cargandoPuestos = false;
        });
        return;
      }
      final inicial = widget.puestoInicialId;
      final elegido = inicial != null && lista.any((p) => p.id == inicial)
          ? inicial
          : lista.first.id;
      setState(() {
        _puestos = lista;
        _puestoId = elegido;
        _cargandoPuestos = false;
      });
      await _cargarPuesto(elegido);
    } on PuestosMofException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.mensaje;
        _cargandoPuestos = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudo cargar la lista de puestos.';
        _cargandoPuestos = false;
      });
    }
  }

  Future<void> _cargarPuesto(int puestoId) async {
    setState(() {
      _puestoId = puestoId;
      _cargandoDetalle = true;
      _error = null;
      _mensajeExito = null;
      _hayCambios = false;
    });
    try {
      final mof = await widget.puestosSource.obtenerDeseablesMof(puestoId);
      final config = await widget.repositorio.cargar(
        puestoId,
        requisitosDeseablesMof: mof.requisitosDeseables,
      );
      if (!mounted) return;
      setState(() {
        _config = config;
        _cargandoDetalle = false;
      });
    } on PuestosMofException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.mensaje;
        _cargandoDetalle = false;
      });
    } on ConfiguracionPuestoException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.mensaje;
        _cargandoDetalle = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudo cargar la configuración del puesto.';
        _cargandoDetalle = false;
      });
    }
  }

  PuestoParaConfigurar? get _puestoActual {
    final id = _puestoId;
    if (id == null) return null;
    for (final p in _puestos) {
      if (p.id == id) return p;
    }
    return null;
  }

  void _actualizarPeso(int indice, int nuevoPeso) {
    final cfg = _config;
    if (cfg == null) return;
    final lista = List<PesoRequisitoDeseable>.from(cfg.pesosDeseables);
    lista[indice] = lista[indice].copyWith(peso: nuevoPeso.clamp(0, 100));
    setState(() {
      _config = cfg.copyWith(pesosDeseables: lista);
      _hayCambios = true;
      _mensajeExito = null;
    });
  }

  void _repartirEquitativamente() {
    final cfg = _config;
    if (cfg == null || cfg.pesosDeseables.isEmpty) return;
    final n = cfg.pesosDeseables.length;
    final base = 100 ~/ n;
    var resto = 100 % n;
    final nuevos = [
      for (final item in cfg.pesosDeseables)
        item.copyWith(peso: base + (resto-- > 0 ? 1 : 0)),
    ];
    setState(() {
      _config = cfg.copyWith(pesosDeseables: nuevos);
      _hayCambios = true;
      _mensajeExito = null;
    });
  }

  Future<void> _abrirDialogoPregunta({int? indice}) async {
    final cfg = _config;
    if (cfg == null) return;
    final existente = indice != null ? cfg.preguntas[indice] : null;
    final resultado = await showDialog<PreguntaPuesto>(
      context: context,
      builder: (_) => _DialogoPregunta(
        inicial: existente,
        nuevoId: 'preg-${DateTime.now().microsecondsSinceEpoch}-${_contadorPreguntas++}',
      ),
    );
    if (resultado == null || !mounted) return;
    final lista = List<PreguntaPuesto>.from(cfg.preguntas);
    if (indice != null) {
      lista[indice] = resultado;
    } else {
      lista.add(resultado);
    }
    setState(() {
      _config = cfg.copyWith(preguntas: lista);
      _hayCambios = true;
      _mensajeExito = null;
    });
  }

  void _moverPregunta(int indice, int delta) {
    final cfg = _config;
    if (cfg == null) return;
    final destino = indice + delta;
    if (destino < 0 || destino >= cfg.preguntas.length) return;
    final lista = List<PreguntaPuesto>.from(cfg.preguntas);
    final item = lista.removeAt(indice);
    lista.insert(destino, item);
    setState(() {
      _config = cfg.copyWith(preguntas: lista);
      _hayCambios = true;
      _mensajeExito = null;
    });
  }

  void _eliminarPregunta(int indice) {
    final cfg = _config;
    if (cfg == null) return;
    final lista = List<PreguntaPuesto>.from(cfg.preguntas)..removeAt(indice);
    setState(() {
      _config = cfg.copyWith(preguntas: lista);
      _hayCambios = true;
      _mensajeExito = null;
    });
  }

  Future<void> _guardar() async {
    final cfg = _config;
    if (cfg == null) return;
    setState(() {
      _guardando = true;
      _error = null;
      _mensajeExito = null;
    });
    try {
      final guardada = await widget.repositorio.guardar(cfg);
      if (!mounted) return;
      final nombre = _puestoActual?.nombre ?? 'el puesto';
      setState(() {
        _config = guardada;
        _guardando = false;
        _hayCambios = false;
        _mensajeExito = 'Configuración guardada para $nombre.';
      });
    } on ConfiguracionPuestoException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.mensaje;
        _guardando = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudo guardar la configuración.';
        _guardando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Configuración del puesto'),
        actions: [
          if (widget.modoEjemplo) const ChipModoEjemplo(),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: _cuerpo(context),
        ),
      ),
    );
  }

  Widget _cuerpo(BuildContext context) {
    if (_cargandoPuestos) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _puestos.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Aviso(mensaje: _error!, icono: Icons.error_outline, tono: TonoAviso.error),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _cargarPuestos,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      );
    }
    if (_puestos.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Aviso(
          mensaje: 'No hay puestos activos disponibles para configurar.',
          icono: Icons.info_outline,
        ),
      );
    }

    final cfg = _config;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _selectorPuesto(context),
        const SizedBox(height: 16),
        if (_error != null) ...[
          Aviso(mensaje: _error!, icono: Icons.error_outline, tono: TonoAviso.error),
          const SizedBox(height: 12),
        ],
        if (_cargandoDetalle)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (cfg != null) ...[
          _tarjetaPesos(context, cfg),
          const SizedBox(height: 16),
          _tarjetaPreguntas(context, cfg),
          const SizedBox(height: 20),
          if (_mensajeExito != null) ...[
            Aviso(
              mensaje: _mensajeExito!,
              icono: Icons.check_circle_outline,
              tono: TonoAviso.exito,
            ),
            const SizedBox(height: 12),
          ],
          _barraGuardar(context),
        ],
      ],
    );
  }

  Widget _selectorPuesto(BuildContext context) {
    final tema = Theme.of(context);
    final actual = _puestoActual;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Puesto a configurar', style: tema.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Define el peso de cada requisito deseable del MOF y las preguntas '
              'específicas para este proceso de selección.',
              style: tema.textTheme.bodySmall?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _puestoId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Puesto activo',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final p in _puestos)
                  DropdownMenuItem<int>(
                    value: p.id,
                    child: Text(
                      '${p.nombre} · ${p.areaNombre}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: _cargandoDetalle || _guardando
                  ? null
                  : (id) {
                      if (id != null && id != _puestoId) _cargarPuesto(id);
                    },
            ),
            if (actual != null && !actual.tieneMof) ...[
              const SizedBox(height: 10),
              const Aviso(
                mensaje: 'Este puesto aún no tiene ficha MOF registrada.',
                icono: Icons.info_outline,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tarjetaPesos(BuildContext context, ConfiguracionPuesto cfg) {
    final tema = Theme.of(context);
    final total = cfg.totalPesos;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Peso de requisitos deseables (MOF)',
                      style: tema.textTheme.titleMedium,
                    ),
                    Text(
                      'Total asignado: $total pts',
                      style: tema.textTheme.bodySmall?.copyWith(
                        color: tema.colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                if (cfg.pesosDeseables.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: _guardando ? null : _repartirEquitativamente,
                    icon: const Icon(Icons.balance_outlined, size: 18),
                    label: const Text('Repartir 100 pts'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (cfg.pesosDeseables.isEmpty)
              const Aviso(
                mensaje: 'Este puesto no tiene requisitos deseables en su ficha MOF.',
                icono: Icons.info_outline,
              )
            else
              for (var i = 0; i < cfg.pesosDeseables.length; i++) ...[
                if (i > 0) const Divider(height: 20),
                _filaPeso(context, i, cfg.pesosDeseables[i]),
              ],
          ],
        ),
      ),
    );
  }

  Widget _filaPeso(
    BuildContext context,
    int indice,
    PesoRequisitoDeseable item,
  ) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(item.requisito, style: tema.textTheme.bodyMedium),
            ),
            const SizedBox(width: 12),
            Chip(
              label: Text('${item.peso} pts'),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        Slider(
          value: item.peso.toDouble(),
          min: 0,
          max: 100,
          divisions: 20,
          label: '${item.peso}',
          onChanged: _guardando
              ? null
              : (v) => _actualizarPeso(indice, v.round()),
        ),
      ],
    );
  }

  Widget _tarjetaPreguntas(BuildContext context, ConfiguracionPuesto cfg) {
    final tema = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Preguntas específicas del puesto (${cfg.preguntas.length})',
                  style: tema.textTheme.titleMedium,
                ),
                FilledButton.tonalIcon(
                  onPressed: _guardando ? null : () => _abrirDialogoPregunta(),
                  icon: const Icon(Icons.add),
                  label: const Text('Agregar pregunta'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (cfg.preguntas.isEmpty)
              const Aviso(
                mensaje: 'Aún no hay preguntas específicas. Agrega la primera para '
                    'solicitarla al postulante.',
                icono: Icons.quiz_outlined,
              )
            else
              for (var i = 0; i < cfg.preguntas.length; i++) ...[
                if (i > 0) const Divider(height: 16),
                _filaPregunta(context, i, cfg.preguntas.length, cfg.preguntas[i]),
              ],
          ],
        ),
      ),
    );
  }

  Widget _filaPregunta(
    BuildContext context,
    int indice,
    int total,
    PreguntaPuesto p,
  ) {
    final tema = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: tema.colorScheme.secondaryContainer,
          child: Text(
            '${indice + 1}',
            style: TextStyle(
              fontSize: 12,
              color: tema.colorScheme.onSecondaryContainer,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(p.texto, style: tema.textTheme.bodyMedium),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  Chip(
                    label: Text(p.tipo.etiqueta),
                    visualDensity: VisualDensity.compact,
                  ),
                  Chip(
                    label: Text(p.obligatoria ? 'Obligatoria' : 'Opcional'),
                    visualDensity: VisualDensity.compact,
                  ),
                  if (p.tipo == TipoPreguntaPuesto.opcionMultiple &&
                      p.opciones.isNotEmpty)
                    Chip(
                      label: Text('Opciones: ${p.opciones.join(', ')}'),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ],
          ),
        ),
        Wrap(
          children: [
            IconButton(
              tooltip: 'Subir',
              icon: const Icon(Icons.arrow_upward, size: 18),
              onPressed: _guardando || indice == 0
                  ? null
                  : () => _moverPregunta(indice, -1),
            ),
            IconButton(
              tooltip: 'Bajar',
              icon: const Icon(Icons.arrow_downward, size: 18),
              onPressed: _guardando || indice == total - 1
                  ? null
                  : () => _moverPregunta(indice, 1),
            ),
            IconButton(
              tooltip: 'Editar',
              icon: const Icon(Icons.edit_outlined, size: 18),
              onPressed: _guardando ? null : () => _abrirDialogoPregunta(indice: indice),
            ),
            IconButton(
              tooltip: 'Eliminar',
              icon: const Icon(Icons.delete_outline, size: 18),
              onPressed: _guardando ? null : () => _eliminarPregunta(indice),
            ),
          ],
        ),
      ],
    );
  }

  Widget _barraGuardar(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          _hayCambios
              ? 'Tienes cambios sin guardar.'
              : 'Sin cambios pendientes.',
          style: Theme.of(context).textTheme.bodySmall,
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
          label: Text(_guardando ? 'Guardando…' : 'Guardar configuración'),
        ),
      ],
    );
  }
}

class _DialogoPregunta extends StatefulWidget {
  const _DialogoPregunta({required this.nuevoId, this.inicial});

  final String nuevoId;
  final PreguntaPuesto? inicial;

  @override
  State<_DialogoPregunta> createState() => _DialogoPreguntaState();
}

class _DialogoPreguntaState extends State<_DialogoPregunta> {
  late final TextEditingController _texto =
      TextEditingController(text: widget.inicial?.texto ?? '');
  late final TextEditingController _opciones = TextEditingController(
    text: widget.inicial?.opciones.join(', ') ?? '',
  );
  late TipoPreguntaPuesto _tipo =
      widget.inicial?.tipo ?? TipoPreguntaPuesto.textoCorto;
  late bool _obligatoria = widget.inicial?.obligatoria ?? true;
  String? _error;

  @override
  void dispose() {
    _texto.dispose();
    _opciones.dispose();
    super.dispose();
  }

  void _aceptar() {
    final texto = _texto.text.trim();
    if (texto.isEmpty) {
      setState(() => _error = 'Escribe el texto de la pregunta.');
      return;
    }
    var opciones = const <String>[];
    if (_tipo == TipoPreguntaPuesto.opcionMultiple) {
      opciones = _opciones.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (opciones.length < 2) {
        setState(() => _error = 'Ingresa al menos 2 opciones separadas por coma.');
        return;
      }
    }
    Navigator.of(context).pop(
      PreguntaPuesto(
        id: widget.inicial?.id ?? widget.nuevoId,
        texto: texto,
        tipo: _tipo,
        obligatoria: _obligatoria,
        opciones: opciones,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.inicial == null ? 'Nueva pregunta' : 'Editar pregunta'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _texto,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Pregunta',
                  hintText: 'Ej. ¿Cuentas con brevete A1 vigente?',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<TipoPreguntaPuesto>(
                initialValue: _tipo,
                decoration: const InputDecoration(
                  labelText: 'Tipo de respuesta',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final t in TipoPreguntaPuesto.values)
                    DropdownMenuItem(value: t, child: Text(t.etiqueta)),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _tipo = v);
                },
              ),
              if (_tipo == TipoPreguntaPuesto.opcionMultiple) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _opciones,
                  decoration: const InputDecoration(
                    labelText: 'Opciones (separadas por coma)',
                    hintText: 'Ej. Mañana, Tarde, Noche',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Respuesta obligatoria'),
                value: _obligatoria,
                onChanged: (v) => setState(() => _obligatoria = v),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Aviso(
                  mensaje: _error!,
                  icono: Icons.error_outline,
                  tono: TonoAviso.error,
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _aceptar,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
