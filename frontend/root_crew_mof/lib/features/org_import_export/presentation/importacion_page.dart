import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/files/servicio_archivos.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/formato.dart';
import '../../../core/widgets/aviso.dart';
import '../../../core/widgets/chip_modo_ejemplo.dart';
import '../../org_chart/presentation/widgets/comunes.dart';
import '../data/import_export_repository.dart';
import '../domain/lote_importacion.dart';

/// Importar el organigrama desde Excel/CSV (vista previa con errores por fila,
/// confirmación todo o nada) y exportarlo.
class ImportacionPage extends StatefulWidget {
  const ImportacionPage({
    super.key,
    required this.repositorio,
    required this.archivos,
    this.modoEjemplo = false,
  });

  final ImportExportRepository repositorio;
  final ServicioArchivos archivos;
  final bool modoEjemplo;

  @override
  State<ImportacionPage> createState() => _ImportacionPageState();
}

class _ImportacionPageState extends State<ImportacionPage> {
  static const _maxFilasVisibles = 200;

  ArchivoElegido? _archivo;
  LoteImportacion? _lote;
  bool _subiendo = false;
  bool _confirmando = false;
  String? _error;
  bool _soloErrores = false;

  /// Descarga en curso: 'plantilla-xlsx', 'export-csv', ...
  String? _descargando;

  bool get _ocupado => _subiendo || _confirmando;

  void _avisar(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  // ------------------------------------------------------------ Acciones

  Future<void> _descargar(
    String clave,
    String nombre,
    String formato,
    Future<Uint8List> Function() bajar,
  ) async {
    if (_descargando != null) return;
    setState(() => _descargando = clave);
    try {
      final bytes = await bajar();
      final guardado = await widget.archivos.guardar(
        nombre: '$nombre.$formato',
        bytes: bytes,
        mimeType: TiposMime.de(formato),
      );
      if (guardado && mounted) _avisar('Archivo "$nombre.$formato" descargado.');
    } on Object catch (e) {
      if (mounted) _avisar(mensajeParaUsuario(e));
    } finally {
      if (mounted) setState(() => _descargando = null);
    }
  }

  Future<void> _elegirYSubir() async {
    final ArchivoElegido? archivo;
    try {
      archivo = await widget.archivos.elegir(extensiones: ImportExportRepository.extensiones);
    } on Object {
      _avisar('No se pudo abrir el archivo. Inténtalo de nuevo.');
      return;
    }
    if (archivo == null || !mounted) return;
    setState(() {
      _archivo = archivo;
      _lote = null;
      _error = null;
      _subiendo = true;
      _soloErrores = false;
    });
    try {
      final lote = await widget.repositorio.vistaPrevia(nombre: archivo.nombre, bytes: archivo.bytes);
      if (!mounted) return;
      setState(() {
        _lote = lote;
        _soloErrores = lote.tieneErrores;
      });
    } on Object catch (e) {
      if (mounted) setState(() => _error = mensajeParaUsuario(e));
    } finally {
      if (mounted) setState(() => _subiendo = false);
    }
  }

  Future<void> _confirmar() async {
    final lote = _lote;
    if (lote == null || !lote.sePuedeConfirmar) return;
    final r = lote.resumen;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.cloud_upload_outlined),
        title: const Text('¿Confirmar la carga?'),
        content: Text(
          'Se guardarán ${plural(r.puestosACrear, 'puesto nuevo', 'puestos nuevos')}, '
          '${plural(r.puestosAActualizar, 'puesto actualizado', 'puestos actualizados')} y '
          '${plural(r.areasACrear.length, 'área nueva', 'áreas nuevas')} '
          'en el organigrama de tu empresa.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Confirmar carga')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _confirmando = true;
      _error = null;
    });
    try {
      final confirmado = await widget.repositorio.confirmar(lote.id);
      if (mounted) setState(() => _lote = confirmado);
    } on Object catch (e) {
      if (mounted) setState(() => _error = mensajeParaUsuario(e));
    } finally {
      if (mounted) setState(() => _confirmando = false);
    }
  }

  void _reiniciar() => setState(() {
        _archivo = null;
        _lote = null;
        _error = null;
      });

  // ------------------------------------------------------------ Vista

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Importar y exportar'),
        actions: [if (widget.modoEjemplo) const ChipModoEjemplo()],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
        children: [
          _Centrado(
            child: ColumnaEspaciada(
              espacio: 16,
              children: [
                _pasoPlantilla(),
                _pasoSubir(),
                if (_lote != null) _vistaPrevia(_lote!),
                _exportar(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _botonDescarga({
    required String clave,
    required String texto,
    required IconData icono,
    required VoidCallback onPressed,
  }) {
    final activo = _descargando == clave;
    return OutlinedButton.icon(
      onPressed: _descargando == null ? onPressed : null,
      icon: activo
          ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
          : Icon(icono),
      label: Text(texto),
    );
  }

  Widget _pasoPlantilla() {
    return SeccionCard(
      titulo: '1. Descarga la plantilla oficial',
      icono: Icons.description_outlined,
      subtitulo: 'Llénala con las áreas y puestos de tu empresa. No cambies los nombres de las columnas.',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final f in ['xlsx', 'csv'])
            _botonDescarga(
              clave: 'plantilla-$f',
              texto: f == 'xlsx' ? 'Plantilla Excel' : 'Plantilla CSV',
              icono: f == 'xlsx' ? Icons.grid_on_outlined : Icons.notes_outlined,
              onPressed: () => _descargar(
                'plantilla-$f',
                'plantilla_organigrama',
                f,
                () => widget.repositorio.descargarPlantilla(f),
              ),
            ),
        ],
      ),
    );
  }

  Widget _pasoSubir() {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final archivo = _archivo;
    return SeccionCard(
      titulo: '2. Sube tu archivo y revisa la vista previa',
      icono: Icons.upload_file_outlined,
      subtitulo: 'Formatos .xlsx o .csv, máximo 5 MB. En la vista previa no se guarda nada.',
      child: ColumnaEspaciada(
        children: [
          if (widget.modoEjemplo)
            const Aviso(
              icono: Icons.science_outlined,
              mensaje: 'Datos de ejemplo: la vista previa es la respuesta real del backend para los '
                  'archivos de prueba de Dandy. Un archivo con "error" en el nombre muestra los 9 '
                  'errores de prueba; cualquier otro, una carga válida de 34 filas.',
            ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              border: Border.all(color: cs.outlineVariant),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Builder(builder: (context) {
              final info = Row(
                children: [
                  Icon(
                    archivo == null ? Icons.insert_drive_file_outlined : Icons.task_outlined,
                    size: 32,
                    color: archivo == null ? cs.outline : cs.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: archivo == null
                        ? Text('Ningún archivo elegido', style: TextStyle(color: cs.onSurfaceVariant))
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(archivo.nombre,
                                  overflow: TextOverflow.ellipsis, style: tema.textTheme.titleSmall),
                              Text(_tamano(archivo.bytes.length),
                                  style: tema.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                            ],
                          ),
                  ),
                ],
              );
              final boton = FilledButton.icon(
                onPressed: _ocupado ? null : _elegirYSubir,
                icon: _subiendo
                    ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.folder_open_outlined),
                label: Text(_subiendo ? 'Revisando…' : (archivo == null ? 'Elegir archivo' : 'Elegir otro')),
              );
              // En celular el botón va debajo, a todo el ancho.
              return MediaQuery.sizeOf(context).width < Breakpoints.movil
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [info, const SizedBox(height: 12), boton],
                    )
                  : Row(children: [Expanded(child: info), const SizedBox(width: 12), boton]);
            }),
          ),
          if (_error != null) Aviso(mensaje: _error!, icono: Icons.error_outline, tono: TonoAviso.error),
        ],
      ),
    );
  }

  static String _tamano(int bytes) =>
      bytes < 1024 ? '$bytes B' : '${(bytes / 1024).toStringAsFixed(1)} KB';

  Widget _vistaPrevia(LoteImportacion lote) {
    final r = lote.resumen;
    final confirmado = lote.estado == EstadoLote.confirmado;
    final porFila = lote.erroresPorFila;
    final filas = lote.filas.where((f) => !_soloErrores || porFila.containsKey(f.fila)).toList();
    final visibles = filas.take(_maxFilasVisibles).toList();

    return SeccionCard(
      titulo: confirmado ? '3. Carga confirmada' : '3. Revisa y confirma la carga',
      icono: confirmado ? Icons.check_circle_outline : Icons.fact_check_outlined,
      subtitulo: lote.archivoNombre,
      child: ColumnaEspaciada(
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Indicador(valor: r.totalFilas, texto: 'filas leídas', icono: Icons.table_rows_outlined),
              _Indicador(valor: r.filasValidas, texto: 'filas válidas', icono: Icons.check_circle_outline),
              _Indicador(
                valor: r.filasConErrores,
                texto: 'con errores',
                icono: Icons.error_outline,
                alerta: r.filasConErrores > 0,
              ),
              _Indicador(valor: r.areasACrear.length, texto: 'áreas nuevas', icono: Icons.domain_add_outlined),
              _Indicador(valor: r.puestosACrear, texto: 'puestos nuevos', icono: Icons.badge_outlined),
              _Indicador(valor: r.puestosAActualizar, texto: 'a actualizar', icono: Icons.edit_note_outlined),
            ],
          ),
          if (confirmado)
            Aviso(
              tono: TonoAviso.exito,
              icono: Icons.check_circle_outline,
              mensaje: 'Listo: el organigrama se actualizó'
                  '${lote.confirmadoEn == null ? '' : ' el ${formatearFecha(lote.confirmadoEn!.toLocal())}'}. '
                  'Puedes exportarlo abajo para revisarlo.',
            )
          else if (lote.tieneErrores)
            Aviso(
              tono: TonoAviso.error,
              icono: Icons.report_gmailerrorred_outlined,
              mensaje: 'Hay ${plural(lote.errores.length, 'error', 'errores')} en '
                  '${plural(r.filasConErrores, 'fila')}. Corrígelos en tu archivo y vuelve a subirlo: '
                  'la carga es todo o nada, así que aún no se guardó nada.',
            )
          else
            const Aviso(
              tono: TonoAviso.info,
              icono: Icons.info_outline,
              mensaje: 'El archivo no tiene errores. Revisa las filas y confirma la carga.',
            ),
          if (lote.tieneErrores)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Mostrar solo filas con errores'),
              value: _soloErrores,
              onChanged: (v) => setState(() => _soloErrores = v),
            ),
          LayoutBuilder(
            builder: (context, c) => c.maxWidth < Breakpoints.movil + 100
                ? _FilasMovil(filas: visibles, errores: porFila)
                : _TablaFilas(filas: visibles, errores: porFila),
          ),
          if (filas.length > visibles.length)
            Text('Mostrando ${visibles.length} de ${filas.length} filas.',
                style: Theme.of(context).textTheme.bodySmall),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!confirmado)
                TextButton(onPressed: _ocupado ? null : _reiniciar, child: const Text('Cancelar')),
              if (confirmado)
                OutlinedButton.icon(
                  onPressed: _reiniciar,
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('Importar otro archivo'),
                )
              else
                FilledButton.icon(
                  onPressed: lote.sePuedeConfirmar && !_ocupado ? _confirmar : null,
                  icon: _confirmando
                      ? const SizedBox.square(
                          dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.cloud_upload_outlined),
                  label: Text(lote.tieneErrores
                      ? 'Corrige los errores para confirmar'
                      : 'Confirmar carga'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _exportar() {
    return SeccionCard(
      titulo: 'Exportar organigrama actual',
      icono: Icons.download_outlined,
      subtitulo: 'Descarga las áreas y puestos de tu empresa con las mismas columnas de la plantilla.',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final f in ['xlsx', 'csv'])
            _botonDescarga(
              clave: 'export-$f',
              texto: f == 'xlsx' ? 'Exportar Excel' : 'Exportar CSV',
              icono: f == 'xlsx' ? Icons.grid_on_outlined : Icons.notes_outlined,
              onPressed: () {
                final hoy = DateTime.now();
                final fecha = '${hoy.year}-${hoy.month.toString().padLeft(2, '0')}-'
                    '${hoy.day.toString().padLeft(2, '0')}';
                _descargar('export-$f', 'organigrama_$fecha', f, () => widget.repositorio.exportar(f));
              },
            ),
        ],
      ),
    );
  }
}

class _Centrado extends StatelessWidget {
  const _Centrado({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1040), child: child),
      );
}

class _Indicador extends StatelessWidget {
  const _Indicador({required this.valor, required this.texto, required this.icono, this.alerta = false});

  final int valor;
  final String texto;
  final IconData icono;
  final bool alerta;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final color = alerta ? cs.error : cs.primary;
    return Container(
      width: 150,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: alerta ? cs.errorContainer.withValues(alpha: 0.4) : cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icono, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$valor',
                    style: tema.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, color: color)),
                Text(texto, style: tema.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Columnas que se muestran en la vista previa (de la plantilla oficial).
const _columnas = <(String, String)>[
  ('codigo_puesto', 'Código'),
  ('puesto', 'Puesto'),
  ('area', 'Área'),
  ('area_padre', 'Área padre'),
  ('tipo_area', 'Tipo de área'),
  ('reporta_a', 'Reporta a'),
  ('estado', 'Estado'),
];

String _accion(String? a) => switch (a) {
      'crear' => 'Crear',
      'actualizar' => 'Actualizar',
      _ => 'Solo área',
    };

class _TablaFilas extends StatelessWidget {
  const _TablaFilas({required this.filas, required this.errores});

  final List<FilaImportada> filas;
  final Map<int, List<ErrorFila>> errores;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    if (filas.isEmpty) return const Text('No hay filas para mostrar.');
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: cs.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStatePropertyAll(cs.surfaceContainerHigh),
          dataRowMinHeight: 48,
          dataRowMaxHeight: double.infinity,
          columnSpacing: 20,
          columns: [
            const DataColumn(label: Text('Fila'), numeric: true),
            const DataColumn(label: Text('Resultado')),
            for (final c in _columnas) DataColumn(label: Text(c.$2)),
            const DataColumn(label: Text('Errores')),
          ],
          rows: [
            for (final f in filas)
              _fila(context, f, errores[f.fila] ?? const []),
          ],
        ),
      ),
    );
  }

  DataRow _fila(BuildContext context, FilaImportada f, List<ErrorFila> errs) {
    final cs = Theme.of(context).colorScheme;
    final conError = errs.isNotEmpty;
    final columnasConError = {for (final e in errs) e.columna};
    return DataRow(
      color: conError ? WidgetStatePropertyAll(cs.errorContainer.withValues(alpha: 0.35)) : null,
      cells: [
        DataCell(Text('${f.fila}')),
        DataCell(
          conError
              ? Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.error, color: cs.error, size: 18),
                  const SizedBox(width: 4),
                  Text('Con error', style: TextStyle(color: cs.error)),
                ])
              : Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.check_circle, color: cs.primary, size: 18),
                  const SizedBox(width: 4),
                  Text(_accion(f.accion)),
                ]),
        ),
        for (final c in _columnas)
          DataCell(
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: Text(
                f.dato(c.$1).isEmpty ? '—' : f.dato(c.$1),
                style: columnasConError.contains(c.$1)
                    ? TextStyle(color: cs.error, fontWeight: FontWeight.bold)
                    : null,
              ),
            ),
          ),
        DataCell(
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: conError
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final e in errs)
                          Text('• ${e.columna}: ${e.motivo}', style: TextStyle(color: cs.onErrorContainer)),
                      ],
                    ),
                  )
                : const Text('—'),
          ),
        ),
      ],
    );
  }
}

class _FilasMovil extends StatelessWidget {
  const _FilasMovil({required this.filas, required this.errores});

  final List<FilaImportada> filas;
  final Map<int, List<ErrorFila>> errores;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    if (filas.isEmpty) return const Text('No hay filas para mostrar.');
    return ColumnaEspaciada(
      espacio: 8,
      children: [
        for (final f in filas)
          Builder(builder: (context) {
            final errs = errores[f.fila] ?? const <ErrorFila>[];
            final conError = errs.isNotEmpty;
            final titulo = f.dato('puesto').isNotEmpty ? f.dato('puesto') : f.dato('area');
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: conError ? cs.errorContainer.withValues(alpha: 0.35) : null,
                border: Border.all(color: conError ? cs.error : cs.outlineVariant),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(conError ? Icons.error : Icons.check_circle,
                          size: 18, color: conError ? cs.error : cs.primary),
                      const SizedBox(width: 6),
                      Text('Fila ${f.fila}', style: tema.textTheme.labelLarge),
                      const Spacer(),
                      Text(conError ? 'Con error' : _accion(f.accion), style: tema.textTheme.labelMedium),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(titulo.isEmpty ? '(sin nombre)' : titulo, style: tema.textTheme.titleSmall),
                  Text(
                    [
                      if (f.dato('codigo_puesto').isNotEmpty) f.dato('codigo_puesto'),
                      if (f.dato('area').isNotEmpty) 'Área: ${f.dato('area')}',
                      if (f.dato('reporta_a').isNotEmpty) 'Reporta a: ${f.dato('reporta_a')}',
                    ].join(' · '),
                    style: tema.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                  for (final e in errs)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('• ${e.columna}: ${e.motivo}', style: TextStyle(color: cs.onErrorContainer)),
                    ),
                ],
              ),
            );
          }),
      ],
    );
  }
}
