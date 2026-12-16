import 'package:dio/dio.dart';
import '../../../core/api/api_client.dart';
import '../../../core/auth/current_user.dart';
import '../../../core/storage/secure_storage.dart';

class AuthRepository {
  final Dio _dio = ApiClient.instance.dio;

  /// Devuelve true si el login fue exitoso. Lanza DioException en error de red
  /// o validación (422), o retorna false si las credenciales fueron rechazadas (401).
  Future<bool> login(String username, String password) async {
    try {
      final response = await _dio.post('/auth/login', data: {
        'username': username.trim().toLowerCase(),
        'password': password,
      });
      final data = Map<String, dynamic>.from(response.data as Map);
      final token = data['token'] as String;
      await SecureStorage.instance.saveToken(token);

      if (data['user'] is Map) {
        CurrentUser.instance.setFromJson(Map<String, dynamic>.from(data['user'] as Map));
      }

      // Pedimos /auth/me justo después para garantizar el perfil completo
      // (incluido username, role y branch_id) que gobierna la pantalla inicial.
      final me = await _dio.get('/auth/me');
      CurrentUser.instance.setFromJson(_extractUserMap(me.data));

      return true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) return false;
      rethrow; // errores de red/servidor/validación se propagan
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
      CurrentUser.instance.setFromJson(_extractUserMap(me.data));
      return true;
    } on DioException {
      return false;
    }
  }

  Map<String, dynamic> _extractUserMap(dynamic raw) {
    final map = Map<String, dynamic>.from(raw as Map);
    if (map['user'] is Map && map['id'] == null) {
      return Map<String, dynamic>.from(map['user'] as Map);
    }
    return map;
  }
}