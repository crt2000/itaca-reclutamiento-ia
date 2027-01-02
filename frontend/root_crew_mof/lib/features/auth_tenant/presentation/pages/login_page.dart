import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/widgets/aviso.dart';
import '../../domain/entities/rol.dart';
import '../../domain/validators/validadores.dart';
import '../sesion_controller.dart';
import 'activar_cuenta_page.dart';

/// Usuario de prueba que se muestra solo en modo de ejemplo.
class UsuarioDemo {
  const UsuarioDemo({required this.email, required this.rol, required this.empresa});

  final String email;
  final Rol rol;
  final String empresa;
}

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.sesion,
    this.usuariosDemo = const [],
    this.passwordDemo,
    this.alSeguirPostulacion,
    this.alVerOfertas,
  });

  final SesionController sesion;

  /// Abre la consulta pública de una postulación (sin iniciar sesión).
  final VoidCallback? alSeguirPostulacion;

  /// S7-3: abre el portal público de convocatorias (sin iniciar sesión).
  final VoidCallback? alVerOfertas;

  /// Atajos para la demo (vacío con la API real).
  final List<UsuarioDemo> usuariosDemo;
  final String? passwordDemo;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _focoPassword = FocusNode();
  bool _ocultar = true;
  bool _enviando = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _focoPassword.dispose();
    super.dispose();
  }

  Future<void> _ingresar() async {
    if (_enviando) return;
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _enviando = true);
    try {
      await widget.sesion.iniciarSesion(email: _email.text, password: _password.text);
      TextInput.finishAutofillContext();
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _error = mensajeParaUsuario(e);
        _enviando = false;
      });
      // Se borra la contraseña tras un intento fallido; el correo se conserva.
      _password.clear();
      _focoPassword.requestFocus();
    }
  }

  Future<void> _abrirActivacion() async {
    setState(() => _error = null);
    final activada = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ActivarCuentaPage(activar: widget.sesion.activarCuenta)),
    );
    if (activada == true && mounted) {
      // Muestra el aviso de cuenta activada y deja listo el campo de correo.
      setState(() => _password.clear());
    }
  }

  void _usarDemo(UsuarioDemo u) {
    setState(() {
      _email.text = u.email;
      _password.text = widget.passwordDemo ?? '';
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final aviso = widget.sesion.aviso;
    return Scaffold(
      backgroundColor: cs.surfaceContainerLow,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Marca(),
                  const SizedBox(height: 24),
                  Card(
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
                              Text('Iniciar sesión', style: tema.textTheme.headlineSmall),
                              const SizedBox(height: 4),
                              Text(
                                'Ingresa con el correo de tu empresa.',
                                style: tema.textTheme.bodyMedium
                                    ?.copyWith(color: cs.onSurfaceVariant),
                              ),
                              const SizedBox(height: 20),
                              if (aviso != null && _error == null) ...[
                                widget.sesion.avisoEsExito
                                    ? Aviso(mensaje: aviso, icono: Icons.check_circle_outline, tono: TonoAviso.exito)
                                    : Aviso(mensaje: aviso, icono: Icons.schedule, tono: TonoAviso.info),
                                const SizedBox(height: 16),
                              ],
                              if (_error != null) ...[
                                Aviso(mensaje: _error!, icono: Icons.error_outline, tono: TonoAviso.error),
                                const SizedBox(height: 16),
                              ],
                              TextFormField(
                                controller: _email,
                                enabled: !_enviando,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.username, AutofillHints.email],
                                autocorrect: false,
                                decoration: const InputDecoration(
                                  labelText: 'Correo',
                                  prefixIcon: Icon(Icons.mail_outline),
                                  border: OutlineInputBorder(),
                                ),
                                validator: Validadores.email,
                                onFieldSubmitted: (_) => _focoPassword.requestFocus(),
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _password,
                                focusNode: _focoPassword,
                                enabled: !_enviando,
                                obscureText: _ocultar,
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.password],
                                autocorrect: false,
                                enableSuggestions: false,
                                decoration: InputDecoration(
                                  labelText: 'Contraseña',
                                  prefixIcon: const Icon(Icons.lock_outline),
                                  border: const OutlineInputBorder(),
                                  suffixIcon: IconButton(
                                    tooltip: _ocultar ? 'Mostrar contraseña' : 'Ocultar contraseña',
                                    icon: Icon(_ocultar
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined),
                                    onPressed: () => setState(() => _ocultar = !_ocultar),
                                  ),
                                ),
                                validator: Validadores.password,
                                onFieldSubmitted: (_) => _ingresar(),
                              ),
                              const SizedBox(height: 24),
                              FilledButton(
                                onPressed: _enviando ? null : _ingresar,
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(48),
                                ),
                                child: _enviando
                                    ? const SizedBox.square(
                                        dimension: 20,
                                        child: CircularProgressIndicator(strokeWidth: 2.5),
                                      )
                                    : const Text('Ingresar'),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: _enviando ? null : _abrirActivacion,
                                child: const Text('¿Te invitaron? Activa tu cuenta'),
                              ),
                              if (widget.alVerOfertas != null)
                                TextButton.icon(
                                  onPressed: _enviando ? null : widget.alVerOfertas,
                                  icon: const Icon(Icons.work_outline),
                                  label: const Text('¿Buscas empleo? Mira las convocatorias y postula'),
                                ),
                              if (widget.alSeguirPostulacion != null)
                                TextButton(
                                  onPressed: _enviando ? null : widget.alSeguirPostulacion,
                                  child: const Text('¿Postulaste? Sigue tu postulación'),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (widget.usuariosDemo.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _UsuariosDemo(
                      usuarios: widget.usuariosDemo,
                      password: widget.passwordDemo ?? '',
                      onElegir: _enviando ? null : _usarDemo,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Marca extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    return Column(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: cs.primary,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(Icons.hub_outlined, color: cs.onPrimary, size: 30),
        ),
        const SizedBox(height: 12),
        Text('HUB Ítaca', style: tema.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
        Text(
          'Reclutamiento y selección multiempresa',
          style: tema.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _UsuariosDemo extends StatelessWidget {
  const _UsuariosDemo({required this.usuarios, required this.password, required this.onElegir});

  final List<UsuarioDemo> usuarios;
  final String password;
  final ValueChanged<UsuarioDemo>? onElegir;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: cs.secondaryContainer.withValues(alpha: 0.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: const Icon(Icons.science_outlined),
        title: const Text('Usuarios de prueba'),
        subtitle: Text('Datos de ejemplo · contraseña: $password'),
        shape: const Border(),
        children: [
          for (final u in usuarios)
            ListTile(
              dense: true,
              title: Text(u.rol.etiqueta),
              subtitle: Text('${u.email} · ${u.empresa}'),
              trailing: const Icon(Icons.north_west, size: 18),
              onTap: onElegir == null ? null : () => onElegir!(u),
            ),
        ],
      ),
    );
  }
}
