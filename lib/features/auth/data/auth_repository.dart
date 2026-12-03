import 'package:dio/dio.dart';
import '../../../core/api/api_client.dart';
import '../../../core/auth/current_user.dart';
import '../../../core/storage/secure_storage.dart';

class AuthRepository {
  final Dio _dio = ApiClient.instance.dio;

  /// Devuelve true si el login fue exitoso. Lanza DioException en error de red,
  /// o retorna false si las credenciales fueron rechazadas (401).
  Future<bool> login(String email, String password) async {
    try {
      final response = await _dio.post('/auth/login', data: {
        'email': email,
        'password': password,
      });
      final token = response.data['token'] as String;
      await SecureStorage.instance.saveToken(token);

      // El payload de /auth/login puede venir recortado (sin branch_id);
      // pedimos /auth/me justo después para tener el usuario completo,
      // incluido el rol, que gobierna qué pantalla de inicio se muestra.
      final me = await _dio.get('/auth/me');
      CurrentUser.instance.setFromJson(Map<String, dynamic>.from(me.data));

      return true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) return false;
      rethrow; // errores de red/servidor se propagan para mostrar mensaje distinto
    }
  }

  /// Cambia la contraseña del usuario autenticado.
  /// POST /api/v1/auth/change-password
  Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
  }) async {
    final response = await _dio.post('/auth/change-password', data: {
      'current_password': currentPassword,
      'password': password,
      'password_confirmation': passwordConfirmation,
    });
    return Map<String, dynamic>.from(response.data);
  }

  Future<void> logout() async {
    try {
      await _dio.post('/auth/logout');
    } finally {
      await SecureStorage.instance.clearToken();
      CurrentUser.instance.clear();
    }
  }

  /// Valida que el token guardado siga siendo válido contra el backend,
  /// y de paso recarga el usuario actual (por si se reabrió la app y
  /// CurrentUser quedó vacío en memoria).
  Future<bool> checkSession() async {
    final token = await SecureStorage.instance.readToken();
    if (token == null) return false;
    try {
      final me = await _dio.get('/auth/me');
      CurrentUser.instance.setFromJson(Map<String, dynamic>.from(me.data));
      return true;
    } on DioException {
      return false;
    }
  }
}