import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/widgets/aviso.dart';
import '../../domain/validators/validadores.dart';

/// Activación de una cuenta invitada (POST /api/v1/auth/activar).
///
/// Quien recibe la invitación pega el código de un solo uso que le llegó por
/// correo y crea su contraseña. Al terminar vuelve al login (devuelve `true`).
class ActivarCuentaPage extends StatefulWidget {
  const ActivarCuentaPage({super.key, required this.activar});

  /// Envía el código y la contraseña. Lanza [ApiException] si no se puede.
  final Future<void> Function({required String codigo, required String password}) activar;

  @override
  State<ActivarCuentaPage> createState() => _ActivarCuentaPageState();
}

class _ActivarCuentaPageState extends State<ActivarCuentaPage> {
  final _form = GlobalKey<FormState>();
  final _codigo = TextEditingController();
  final _password = TextEditingController();
  final _confirmacion = TextEditingController();
  final _focoPassword = FocusNode();
  final _focoConfirmacion = FocusNode();
  bool _ocultar = true;
  bool _enviando = false;
  String? _error;

  @override
  void dispose() {
    _codigo.dispose();
    _password.dispose();
    _confirmacion.dispose();
    _focoPassword.dispose();
    _focoConfirmacion.dispose();
    super.dispose();
  }

  Future<void> _activar() async {
    if (_enviando) return;
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _enviando = true);
    try {
      await widget.activar(codigo: _codigo.text, password: _password.text);
      TextInput.finishAutofillContext();
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException && e.noAutorizado
            ? 'El código no es válido, ya se usó o venció (dura 24 horas). '
                'Pide al administrador de tu empresa que te envíe una nueva invitación.'
            : mensajeParaUsuario(e);
        _enviando = false;
      });
    }
  }

  String? _validarConfirmacion(String? valor) {
    if (valor == null || valor.isEmpty) return 'Repite la contraseña.';
    if (valor != _password.text) return 'Las contraseñas no coinciden.';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    return Scaffold(
      backgroundColor: cs.surfaceContainerLow,
      appBar: AppBar(
        backgroundColor: cs.surfaceContainerLow,
        title: const Text('Activar cuenta'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                margin: EdgeInsets.zero,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: cs.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _form,
                    child: AutofillGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Crea tu contraseña', style: tema.textTheme.headlineSmall),
                          const SizedBox(height: 4),
                          Text(
                            'Pega el código de activación que te llegó por correo. '
                            'Es de un solo uso y vence en 24 horas.',
                            style: tema.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                          ),
                          const SizedBox(height: 20),
                          if (_error != null) ...[
                            Aviso(mensaje: _error!, icono: Icons.error_outline, tono: TonoAviso.error),
                            const SizedBox(height: 16),
                          ],
                          TextFormField(
                            controller: _codigo,
                            enabled: !_enviando,
                            autofocus: true,
                            autocorrect: false,
                            enableSuggestions: false,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.oneTimeCode],
                            decoration: const InputDecoration(
                              labelText: 'Código de activación',
                              prefixIcon: Icon(Icons.key_outlined),
                              border: OutlineInputBorder(),
                            ),
                            validator: Validadores.codigoActivacion,
                            onFieldSubmitted: (_) => _focoPassword.requestFocus(),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _password,
                            focusNode: _focoPassword,
                            enabled: !_enviando,
                            obscureText: _ocultar,
                            autocorrect: false,
                            enableSuggestions: false,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.newPassword],
                            decoration: InputDecoration(
                              labelText: 'Nueva contraseña',
                              helperText: 'Mínimo 12 caracteres. Una frase fácil de recordar es más segura.',
                              helperMaxLines: 2,
                              prefixIcon: const Icon(Icons.lock_outline),
                              border: const OutlineInputBorder(),
                              suffixIcon: IconButton(
                                tooltip: _ocultar ? 'Mostrar contraseña' : 'Ocultar contraseña',
                                icon: Icon(_ocultar ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                                onPressed: () => setState(() => _ocultar = !_ocultar),
                              ),
                            ),
                            validator: Validadores.passwordNueva,
                            onFieldSubmitted: (_) => _focoConfirmacion.requestFocus(),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _confirmacion,
                            focusNode: _focoConfirmacion,
                            enabled: !_enviando,
                            obscureText: _ocultar,
                            autocorrect: false,
                            enableSuggestions: false,
                            textInputAction: TextInputAction.done,
                            decoration: const InputDecoration(
                              labelText: 'Repite la contraseña',
                              prefixIcon: Icon(Icons.lock_outline),
                              border: OutlineInputBorder(),
                            ),
                            validator: _validarConfirmacion,
                            onFieldSubmitted: (_) => _activar(),
                          ),
                          const SizedBox(height: 24),
                          FilledButton(
                            onPressed: _enviando ? null : _activar,
                            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                            child: _enviando
                                ? const SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2.5),
                                  )
                                : const Text('Activar cuenta'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
