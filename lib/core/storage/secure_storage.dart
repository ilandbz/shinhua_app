import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Wrapper sobre flutter_secure_storage. Nunca guardar el token en
/// SharedPreferences ni en variables estáticas en memoria únicamente.
class SecureStorage {
  SecureStorage._internal();
  static final SecureStorage instance = SecureStorage._internal();

  final _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static const _tokenKey = 'auth_token';
  static const _biometricoKey = 'biometrico_activado';

  Future<void> saveToken(String token) => _storage.write(key: _tokenKey, value: token);

  Future<String?> readToken() => _storage.read(key: _tokenKey);

  Future<void> clearToken() => _storage.delete(key: _tokenKey);

  Future<void> setBiometricoActivado(bool activado) =>
      _storage.write(key: _biometricoKey, value: activado.toString());

  Future<bool> isBiometricoActivado() async {
    final value = await _storage.read(key: _biometricoKey);
    return value == 'true';
  }
}