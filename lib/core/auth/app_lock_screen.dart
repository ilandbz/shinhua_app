import 'package:flutter/material.dart';
import 'biometric_service.dart';

/// Pantalla de bloqueo mostrada ENCIMA de lo que sea que el usuario esté
/// viendo, cada vez que la app vuelve de segundo plano (no solo al abrirla
/// fría). Exige huella/rostro antes de dejar continuar.
class AppLockScreen extends StatefulWidget {
  const AppLockScreen({super.key, required this.onDesbloqueado});

  final VoidCallback onDesbloqueado;

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  bool _intentando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Intenta automáticamente apenas se muestra el bloqueo, sin que el
    // usuario tenga que tocar nada primero.
    WidgetsBinding.instance.addPostFrameCallback((_) => _intentarDesbloquear());
  }

  Future<void> _intentarDesbloquear() async {
    setState(() {
      _intentando = true;
      _error = null;
    });
    final ok = await BiometricService.instance.autenticar(
      razon: 'Confirma tu huella para continuar',
    );
    if (!mounted) return;
    if (ok) {
      widget.onDesbloqueado();
    } else {
      setState(() => _error = 'No se pudo verificar. Intenta de nuevo.');
    }
    setState(() => _intentando = false);
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.fingerprint_rounded, size: 72, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 20),
                const Text('App bloqueada', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                const Text('Confirma tu huella para continuar', textAlign: TextAlign.center),
                const SizedBox(height: 24),
                if (_error != null) ...[
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                  const SizedBox(height: 16),
                ],
                FilledButton.icon(
                  onPressed: _intentando ? null : _intentarDesbloquear,
                  icon: _intentando
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.fingerprint_rounded),
                  label: const Text('Desbloquear'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}