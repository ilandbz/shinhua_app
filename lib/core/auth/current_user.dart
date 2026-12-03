/// Guarda los datos del usuario logueado (incluido el rol) en memoria
/// durante la sesión de la app. Se llena al hacer login o al validar
/// sesión en el splash, y se limpia al cerrar sesión.
class CurrentUser {
  CurrentUser._internal();
  static final CurrentUser instance = CurrentUser._internal();

  int? id;
  String? name;
  String? email;
  String? role; // admin|conductor|counter
  int? branchId;

  bool get isAdmin => role == 'admin';
  bool get isConductor => role == 'conductor';
  bool get isCounter => role == 'counter';

  void setFromJson(Map<String, dynamic> json) {
    id = json['id'] as int?;
    name = json['name'] as String?;
    email = json['email'] as String?;
    role = json['role'] as String?;
    branchId = json['branch_id'] as int?;
  }

  void clear() {
    id = null;
    name = null;
    email = null;
    role = null;
    branchId = null;
  }
}