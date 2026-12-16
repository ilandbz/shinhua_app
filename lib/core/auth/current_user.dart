/// Guarda los datos del usuario logueado (incluido el rol) en memoria
/// durante la sesión de la app. Se llena al hacer login o al validar
/// sesión en el splash, y se limpia al cerrar sesión.
class CurrentUser {
  CurrentUser._internal();
  static final CurrentUser instance = CurrentUser._internal();

  int? id;
  String? name;
  String username = '';
  String? email;
  String? role; // admin|conductor|counter
  int? branchId;

  bool get isAdmin => role == 'admin';
  bool get isConductor => role == 'conductor';
  bool get isCounter => role == 'counter';

  /// Identificador visual principal del usuario (`@username` si existe).
  String get displayHandle {
    if (username.isNotEmpty) return '@$username';
    if (email != null && email!.isNotEmpty) return email!;
    return '';
  }

  /// Etiqueta legible en español del rol del usuario autenticado.
  String get roleLabel => switch (role) {
        'admin' => 'Administrador',
        'conductor' => 'Conductor',
        'counter' => 'Counter / Ventanilla',
        _ => role?.isNotEmpty == true ? role! : 'Operador',
      };

  /// Iniciales del nombre del usuario para avatares en la UI.
  String get initials {
    final raw = (name ?? (username.isNotEmpty ? username : null) ?? email ?? 'U').trim();
    if (raw.isEmpty) return 'U';
    final parts = raw.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return raw.substring(0, raw.length >= 2 ? 2 : 1).toUpperCase();
  }

  void setFromJson(Map<String, dynamic> json) {
    id = _toNullableInt(json['id']);
    name = _toNullableString(json['name']);
    email = _toNullableString(json['email']);
    final rawUsername = _toNullableString(json['username']);
    username = rawUsername ?? (email ?? '');
    role = _toNullableString(json['role']);
    branchId = _toNullableInt(json['branch_id']);
  }

  void clear() {
    id = null;
    name = null;
    username = '';
    email = null;
    role = null;
    branchId = null;
  }

  static int? _toNullableInt(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  static String? _toNullableString(dynamic value) {
    if (value == null) return null;
    final trimmed = value.toString().trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}