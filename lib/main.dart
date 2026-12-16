import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/auth/app_lock_screen.dart';
import 'core/auth/current_user.dart';
import 'core/storage/secure_storage.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/auth/presentation/change_password_screen.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/trips/presentation/home_screen.dart';
import 'features/trips/presentation/home_admin_screen.dart';

void main() {
  runApp(const ProviderScope(child: ShinhuaApp()));
}

class ShinhuaApp extends StatelessWidget {
  const ShinhuaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Shinhua Transportes',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF16A34A), // verde Shinhua
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      // Envuelve TODA la app (sin importar en qué pantalla esté el usuario)
      // para poder mostrar el bloqueo por huella al volver de segundo plano.
      builder: (context, child) => _AppLockObserver(child: child!),
      initialRoute: '/splash',
      routes: {
        '/splash': (_) => const _SplashDecider(),
        '/login': (_) => const LoginScreen(),
        '/home': (_) => const HomeScreen(),
        '/home-admin': (_) =>
            CurrentUser.instance.isAdmin ? const HomeAdminScreen() : const HomeScreen(),
        '/change-password': (_) => const ChangePasswordScreen(),
      },
    );
  }
}

/// Detecta cuando la app vuelve de segundo plano (no solo cuando arranca
/// fría) y, si hay sesión + huella activada, muestra un bloqueo encima de
/// lo que sea que el usuario esté viendo — igual que Yape/Interbank.
class _AppLockObserver extends StatefulWidget {
  const _AppLockObserver({required this.child});
  final Widget child;

  @override
  State<_AppLockObserver> createState() => _AppLockObserverState();
}

class _AppLockObserverState extends State<_AppLockObserver> with WidgetsBindingObserver {
  bool _wasPaused = false;
  bool _locked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Usamos específicamente 'paused' (la app realmente pasó a segundo
    // plano), no 'inactive' (interrupciones breves como el propio diálogo
    // de huella o una notificación), para no re-disparar el bloqueo justo
    // después de que el usuario ya se autenticó.
    if (state == AppLifecycleState.paused) {
      _wasPaused = true;
    } else if (state == AppLifecycleState.resumed && _wasPaused) {
      _wasPaused = false;
      _checkLock();
    }
  }

  Future<void> _checkLock() async {
    final token = await SecureStorage.instance.readToken();
    final activado = await SecureStorage.instance.isBiometricoActivado();
    if (token != null && activado && mounted) {
      setState(() => _locked = true);
    }
  }

  void _onDesbloqueado() {
    if (mounted) setState(() => _locked = false);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_locked) AppLockScreen(onDesbloqueado: _onDesbloqueado),
      ],
    );
  }
}

/// Decide, al abrir la app, si hay sesión válida (token + /auth/me responde)
/// para saltar directo a la Home correcta según el rol, o si debe ir a Login.
class _SplashDecider extends StatefulWidget {
  const _SplashDecider();

  @override
  State<_SplashDecider> createState() => _SplashDeciderState();
}

class _SplashDeciderState extends State<_SplashDecider> {
  @override
  void initState() {
    super.initState();
    _decide();
  }

  Future<void> _decide() async {
    final token = await SecureStorage.instance.readToken();
    if (token == null) {
      if (mounted) Navigator.of(context).pushReplacementNamed('/login');
      return;
    }

    final biometricoActivado = await SecureStorage.instance.isBiometricoActivado();
    if (biometricoActivado) {
      // No se auto-loguea en silencio: se manda a Login para que el
      // usuario confirme con huella/rostro (igual que Yape/Interbank).
      if (mounted) Navigator.of(context).pushReplacementNamed('/login');
      return;
    }

    final hasSession = await AuthRepository().checkSession();
    if (!mounted) return;
    if (!hasSession) {
      Navigator.of(context).pushReplacementNamed('/login');
      return;
    }
    final route = CurrentUser.instance.isAdmin ? '/home-admin' : '/home';
    Navigator.of(context).pushReplacementNamed(route);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/logo-shinhua.jpg',
              width: 180,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: 24),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}