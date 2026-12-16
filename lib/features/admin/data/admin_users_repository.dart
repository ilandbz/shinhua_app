import 'package:dio/dio.dart';
import '../../../core/api/api_client.dart';

/// Sucursal resumida asociada a un usuario (`branch` o `GET /api/v1/branches`).
class AdminUserBranch {
  const AdminUserBranch({
    required this.id,
    required this.name,
    this.isActive = true,
  });

  final int id;
  final String name;
  final bool isActive;

  factory AdminUserBranch.fromJson(Map<String, dynamic> json) {
    return AdminUserBranch(
      id: _toInt(json['id']),
      name: json['name']?.toString().trim() ?? 'Sucursal #${json['id'] ?? ''}',
      isActive: json['is_active'] != false,
    );
  }
}

/// Modelo de usuario devuelto por `/api/v1/admin/users`.
class AdminUser {
  const AdminUser({
    required this.id,
    required this.name,
    required this.username,
    this.email,
    required this.role,
    this.branchId,
    this.branch,
    this.createdAt,
  });

  final int id;
  final String name;
  final String username;
  final String? email;
  final String role; // admin | conductor | counter
  final int? branchId;
  final AdminUserBranch? branch;
  final DateTime? createdAt;

  String get displayHandle => username.isNotEmpty ? '@$username' : (email ?? '');

  String get roleLabel => switch (role) {
        'admin' => 'Administrador',
        'conductor' => 'Conductor',
        'counter' => 'Counter',
        _ => role.isNotEmpty ? role : 'Usuario',
      };

  String get initials {
    final raw = (name.trim().isNotEmpty
            ? name
            : (username.isNotEmpty ? username : (email ?? 'U')))
        .trim();
    if (raw.isEmpty) return 'U';
    final parts = raw.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return raw.substring(0, raw.length >= 2 ? 2 : 1).toUpperCase();
  }

  factory AdminUser.fromJson(Map<String, dynamic> json) {
    final email = _toNullableString(json['email']);
    final rawUsername = _toNullableString(json['username']);
    final branchRaw = json['branch'];
    final branch = branchRaw is Map
        ? AdminUserBranch.fromJson(Map<String, dynamic>.from(branchRaw))
        : null;

    return AdminUser(
      id: _toInt(json['id']),
      name: _toNullableString(json['name']) ?? 'Sin nombre',
      username: rawUsername ?? (email ?? ''),
      email: email,
      role: _toNullableString(json['role']) ?? 'conductor',
      branchId: _toNullableInt(json['branch_id']) ?? branch?.id,
      branch: branch,
      createdAt: _parseDate(json['created_at']),
    );
  }
}

/// Repositorio CRUD para Gestión de Usuarios (exclusivo rol `admin`).
class AdminUsersRepository {
  final Dio _dio = ApiClient.instance.dio;

  /// `GET /api/v1/admin/users` con filtros opcionales `role` y `search`.
  Future<List<AdminUser>> getUsers({String? role, String? search}) async {
    final query = <String, dynamic>{};
    if (role != null && role.trim().isNotEmpty) {
      query['role'] = role.trim();
    }
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }

    final response = await _dio.get(
      '/admin/users',
      queryParameters: query.isEmpty ? null : query,
    );

    final raw = response.data;
    final list = raw is List
        ? raw
        : (raw is Map && raw['data'] is List ? raw['data'] as List : const []);

    return list
        .whereType<Map>()
        .map((item) => AdminUser.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  /// `GET /api/v1/admin/users/{id}`
  Future<AdminUser> getUser(int id) async {
    final response = await _dio.get('/admin/users/$id');
    return AdminUser.fromJson(_extractUserMap(response.data));
  }

  /// `POST /api/v1/admin/users`
  Future<AdminUser> createUser({
    required String name,
    required String username,
    String? email,
    required String password,
    required String role,
    int? branchId,
  }) async {
    final normalizedEmail = email?.trim();
    final response = await _dio.post('/admin/users', data: {
      'name': name.trim(),
      'username': username.trim().toLowerCase(),
      'email': (normalizedEmail != null && normalizedEmail.isNotEmpty)
          ? normalizedEmail
          : null,
      'password': password,
      'role': role,
      'branch_id': branchId,
    });
    return AdminUser.fromJson(_extractUserMap(response.data));
  }

  /// `PUT /api/v1/admin/users/{id}`
  /// Solo envía `password` si el admin escribió una nueva contraseña no vacía.
  Future<AdminUser> updateUser(
    int id, {
    required String name,
    required String username,
    String? email,
    String? role,
    int? branchId,
    String? password,
  }) async {
    final normalizedEmail = email?.trim();
    final payload = <String, dynamic>{
      'name': name.trim(),
      'username': username.trim().toLowerCase(),
      'email': (normalizedEmail != null && normalizedEmail.isNotEmpty)
          ? normalizedEmail
          : null,
      'branch_id': branchId,
    };

    if (role != null && role.trim().isNotEmpty) {
      payload['role'] = role.trim();
    }
    if (password != null && password.isNotEmpty) {
      payload['password'] = password;
    }

    final response = await _dio.put('/admin/users/$id', data: payload);
    return AdminUser.fromJson(_extractUserMap(response.data));
  }

  /// `DELETE /api/v1/admin/users/{id}`
  Future<String> deleteUser(int id) async {
    final response = await _dio.delete('/admin/users/$id');
    if (response.data is Map) {
      final msg = (response.data as Map)['message']?.toString().trim();
      if (msg != null && msg.isNotEmpty) return msg;
    }
    return 'Usuario eliminado correctamente.';
  }

  /// `GET /api/v1/branches` — Sucursales disponibles para asignar a usuarios.
  Future<List<AdminUserBranch>> getBranches() async {
    final response = await _dio.get('/branches');
    final raw = response.data;
    final list = raw is List
        ? raw
        : (raw is Map && raw['data'] is List ? raw['data'] as List : const []);

    return list
        .whereType<Map>()
        .map((item) => AdminUserBranch.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  /// Extrae mensajes de error claros de Laravel (`error`, `errors`, `message`).
  static String extractError(
    DioException e, {
    String fallback = 'No se pudo completar la operación.',
  }) {
    final status = e.response?.statusCode;
    final data = e.response?.data;

    if (data is Map) {
      final err = data['error']?.toString().trim();
      if (err != null && err.isNotEmpty) {
        return err;
      }

      if (data['errors'] is Map) {
        final errors = Map<String, dynamic>.from(data['errors'] as Map);
        final lines = <String>[];
        for (final value in errors.values) {
          if (value is List) {
            final joined = value
                .map((v) => v.toString().trim())
                .where((s) => s.isNotEmpty)
                .join(', ');
            if (joined.isNotEmpty) lines.add(joined);
          } else {
            final s = value.toString().trim();
            if (s.isNotEmpty) lines.add(s);
          }
        }
        if (lines.isNotEmpty) return lines.join('\n');
      }

      final msg = data['message']?.toString().trim();
      if (msg != null && msg.isNotEmpty) {
        return msg;
      }
    }

    if (status == 403) {
      return 'No tienes permisos de administrador para realizar esta acción.';
    }
    if (status == 401) {
      return 'Tu sesión ha expirado. Vuelve a iniciar sesión.';
    }
    if (status != null) {
      return '$fallback (HTTP $status)';
    }

    return switch (e.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout =>
        'Tiempo de espera agotado. Intenta nuevamente.',
      DioExceptionType.connectionError =>
        'Sin conexión con el servidor. Verifica tu internet.',
      _ => fallback,
    };
  }
}

Map<String, dynamic> _extractUserMap(dynamic raw) {
  final map = Map<String, dynamic>.from(raw as Map);
  if (map['data'] is Map && map['id'] == null) {
    return Map<String, dynamic>.from(map['data'] as Map);
  }
  if (map['user'] is Map && map['id'] == null) {
    return Map<String, dynamic>.from(map['user'] as Map);
  }
  return map;
}

int _toInt(dynamic value) {
  if (value == null) return 0;
  if (value is num) return value.toInt();
  return num.tryParse(value.toString())?.toInt() ?? 0;
}

int? _toNullableInt(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  return num.tryParse(value.toString())?.toInt();
}

String? _toNullableString(dynamic value) {
  if (value == null) return null;
  final trimmed = value.toString().trim();
  return trimmed.isEmpty ? null : trimmed;
}

DateTime? _parseDate(dynamic raw) {
  if (raw == null) return null;
  return DateTime.tryParse(raw.toString())?.toLocal();
}
