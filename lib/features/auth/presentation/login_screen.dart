import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../../core/auth/biometric_service.dart';
import '../../../core/auth/current_user.dart';
import '../../../core/storage/secure_storage.dart';
import '../data/auth_repository.dart';

void _goToHomeByRole(BuildContext context) {
  final route = CurrentUser.instance.isAdmin ? '/home-admin' : '/home';
  Navigator.of(context).pushReplacementNamed(route);
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _authRepo = AuthRepository();
  bool _loading = false;
  bool _loadingBiometrico = false;
  String? _error;
  bool _obscurePassword = true;

  bool _puedeOfrecerHuella = false; // hay sesión guardada + huella activada + hardware disponible

  @override
  void initState() {
    super.initState();
    _checkDisponibilidadHuella();
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkDisponibilidadHuella() async {
    final token = await SecureStorage.instance.readToken();
    final activada = await SecureStorage.instance.isBiometricoActivado();
    final disponible = await BiometricService.instance.isAvailable();
    if (mounted) {
      setState(() => _puedeOfrecerHuella = token != null && activada && disponible);
    }
  }

  Future<void> _submit() async {
    final username = _usernameCtrl.text.trim().toLowerCase();
    final password = _passCtrl.text;

    if (username.isEmpty) {
      setState(() => _error = 'Ingresa tu nombre de usuario.');
      return;
    }
    if (password.isEmpty) {
      setState(() => _error = 'Ingresa tu contraseña.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final ok = await _authRepo.login(username, password);
      if (!mounted) return;
      if (ok) {
        await _ofrecerActivarHuellaSiCorresponde();
        if (mounted) _goToHomeByRole(context);
      } else {
        setState(() => _error = 'Credenciales incorrectas.');
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final data = e.response?.data;
      String msg = 'No se pudo conectar. Verifica tu conexión.';
      if (data is Map) {
        final err = data['error']?.toString().trim();
        if (err != null && err.isNotEmpty) {
          msg = err;
        } else if (data['errors'] is Map) {
          final errors = Map<String, dynamic>.from(data['errors'] as Map);
          final joined = errors.values
              .map((v) => v is List ? v.join(', ') : v.toString())
              .where((s) => s.trim().isNotEmpty)
              .join(' · ');
          if (joined.isNotEmpty) msg = joined;
        } else if (data['message'] != null && data['message'].toString().trim().isNotEmpty) {
          msg = data['message'].toString().trim();
        }
      }
      setState(() => _error = msg);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No se pudo conectar. Verifica tu conexión.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Tras un login exitoso con contraseña, si el dispositivo tiene huella/
  /// rostro configurado y aún no se activó para esta app, se ofrece
  /// activarlo para no tener que escribir la contraseña la próxima vez.
  Future<void> _ofrecerActivarHuellaSiCorresponde() async {
    final yaActivada = await SecureStorage.instance.isBiometricoActivado();
    if (yaActivada) return;

    final disponible = await BiometricService.instance.isAvailable();
    if (!disponible || !mounted) return;

    final activar = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('¿Activar huella?'),
        content: const Text('Podrás ingresar la próxima vez usando tu huella o rostro, sin escribir tu contraseña.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Ahora no')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Activar')),
        ],
      ),
    );

    if (activar == true) {
      final confirmado = await BiometricService.instance.autenticar(
        razon: 'Confirma tu huella para activarla en Shinhua Transportes',
      );
      if (confirmado) {
        await SecureStorage.instance.setBiometricoActivado(true);
      }
    }
  }

  Future<void> _loginConHuella() async {
    setState(() => _loadingBiometrico = true);
    try {
      final autenticado = await BiometricService.instance.autenticar();
      if (!autenticado) return;

      final sesionValida = await _authRepo.checkSession();
      if (!mounted) return;

      if (sesionValida) {
        _goToHomeByRole(context);
      } else {
        setState(() => _error = 'Tu sesión guardada expiró. Ingresa con tu contraseña.');
      }
    } finally {
      if (mounted) setState(() => _loadingBiometrico = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainerLowest,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Logo / marca
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Image.asset(
                    'assets/images/logo-shinhua.jpg',
                    width: 150,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Transportes Shinhua',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Acceso operativo',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 36),

                // Tarjeta del formulario
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: colorScheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      TextField(
                        controller: _usernameCtrl,
                        keyboardType: TextInputType.text,
                        autocorrect: false,
                        enableSuggestions: false,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'Usuario',
                          hintText: 'Ej. admin o pedro.conductor',
                          prefixIcon: const Icon(Icons.person_outline_rounded),
                          filled: true,
                          fillColor: colorScheme.surfaceContainerLowest,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _passCtrl,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: 'Contraseña',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                            ),
                            onPressed: () {
                              setState(() => _obscurePassword = !_obscurePassword);
                            },
                          ),
                          filled: true,
                          fillColor: colorScheme.surfaceContainerLowest,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (_error != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                          decoration: BoxDecoration(
                            color: colorScheme.errorContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.error_outline_rounded, color: colorScheme.onErrorContainer, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _error!,
                                  style: TextStyle(color: colorScheme.onErrorContainer, fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton(
                          onPressed: _loading ? null : _submit,
                          style: FilledButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: _loading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                                )
                              : const Text('Ingresar', style: TextStyle(fontSize: 16)),
                        ),
                      ),
                      if (_puedeOfrecerHuella) ...[
                        const SizedBox(height: 14),
                        Row(children: [
                          Expanded(child: Divider(color: colorScheme.outlineVariant)),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text('o', style: TextStyle(color: colorScheme.onSurfaceVariant, fontSize: 12)),
                          ),
                          Expanded(child: Divider(color: colorScheme.outlineVariant)),
                        ]),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton.icon(
                            onPressed: _loadingBiometrico ? null : _loginConHuella,
                            icon: _loadingBiometrico
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.fingerprint_rounded),
                            label: const Text('Ingresar con huella'),
                            style: OutlinedButton.styleFrom(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'v0.1.0+1',
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}