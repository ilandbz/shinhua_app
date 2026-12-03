import 'package:local_auth/local_auth.dart';

class BiometricService {
  BiometricService._internal();
  static final BiometricService instance = BiometricService._internal();

  final _auth = LocalAuthentication();

  /// true si el dispositivo tiene hardware biométrico Y el usuario ya
  /// configuró al menos una huella/rostro en el sistema operativo.
  Future<bool> isAvailable() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final isSupported = await _auth.isDeviceSupported();
      if (!canCheck || !isSupported) return false;
      final biometricos = await _auth.getAvailableBiometrics();
      return biometricos.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Muestra el diálogo nativo de huella/rostro. Devuelve true si el
  /// usuario se autenticó correctamente.
  Future<bool> autenticar({String razon = 'Confirma tu identidad para ingresar'}) async {
    try {
      return await _auth.authenticate(
        localizedReason: razon,
        options: const AuthenticationOptions(
          biometricOnly: true, // no cae a PIN/patrón del celular, solo huella/rostro
          stickyAuth: true, // reintenta solo si la app pasa a segundo plano
        ),
      );
    } catch (_) {
      return false;
    }
  }
}