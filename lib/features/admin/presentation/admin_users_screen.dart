import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../../core/auth/current_user.dart';
import '../data/admin_users_repository.dart';

/// Gestión de Usuarios exclusiva para administradores (`/api/v1/admin/users`).
class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _repo = AdminUsersRepository();
  final _searchCtrl = TextEditingController();
  Timer? _debounce;

  List<AdminUser> _users = [];
  List<AdminUserBranch> _branches = [];
  String? _selectedRole; // null = Todos | admin | conductor | counter
  String _searchQuery = '';
  bool _loading = true;
  bool _refreshing = false;
  String? _error;

  static const _roleFilters = <(String?, String)>[
    (null, 'Todos'),
    ('admin', 'Admin'),
    ('conductor', 'Conductor'),
    ('counter', 'Counter'),
  ];

  @override
  void initState() {
    super.initState();
    if (CurrentUser.instance.isAdmin) {
      _loadUsers();
      _loadBranches();
    } else {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadBranches() async {
    try {
      final list = await _repo.getBranches();
      if (!mounted) return;
      setState(() => _branches = list);
    } catch (_) {
      // No bloquea el listado principal; el formulario puede reintentar si está vacío.
    }
  }

  Future<void> _loadUsers({bool silent = false}) async {
    if (!mounted) return;
    setState(() {
      if (silent && _users.isNotEmpty) {
        _refreshing = true;
      } else {
        _loading = true;
      }
      _error = null;
    });

    try {
      final list = await _repo.getUsers(
        role: _selectedRole,
        search: _searchQuery.isEmpty ? null : _searchQuery,
      );
      if (!mounted) return;
      setState(() {
        _users = list;
        _loading = false;
        _refreshing = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = AdminUsersRepository.extractError(
          e,
          fallback: 'No se pudo cargar la lista de usuarios.',
        );
        _loading = false;
        _refreshing = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudo cargar la lista de usuarios. Verifica tu conexión.';
        _loading = false;
        _refreshing = false;
      });
    }
  }

  void _onSearchChanged(String value) {
    setState(() {}); // actualiza visibilidad del botón limpiar
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      final trimmed = value.trim();
      if (trimmed == _searchQuery) return;
      _searchQuery = trimmed;
      _loadUsers(silent: true);
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchCtrl.clear();
    if (_searchQuery.isNotEmpty) {
      _searchQuery = '';
      _loadUsers(silent: true);
    } else {
      setState(() {});
    }
  }

  void _selectRole(String? role) {
    if (_selectedRole == role) return;
    setState(() => _selectedRole = role);
    _loadUsers(silent: true);
  }

  void _resetFilters() {
    _debounce?.cancel();
    _searchCtrl.clear();
    setState(() {
      _selectedRole = null;
      _searchQuery = '';
    });
    _loadUsers();
  }

  Future<void> _openUserForm({AdminUser? user}) async {
    if (_branches.isEmpty) {
      await _loadBranches();
      if (!mounted) return;
    }

    final saved = await showModalBottomSheet<AdminUser>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => _UserFormSheet(
        repo: _repo,
        branches: _branches,
        editingUser: user,
      ),
    );

    if (saved == null || !mounted) return;

    // Si el admin editó su propia cuenta, sincronizar CurrentUser en memoria.
    if (saved.id == CurrentUser.instance.id) {
      CurrentUser.instance.name = saved.name;
      CurrentUser.instance.username = saved.username;
      CurrentUser.instance.email = saved.email;
      CurrentUser.instance.branchId = saved.branchId;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          user == null
              ? 'Usuario @${saved.username} creado correctamente.'
              : 'Usuario @${saved.username} actualizado.',
        ),
      ),
    );
    _loadUsers(silent: true);
  }

  Future<void> _confirmDelete(AdminUser user) async {
    if (user.id == CurrentUser.instance.id) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.delete_forever_rounded, color: Colors.red.shade600, size: 36),
        title: const Text('Eliminar usuario'),
        content: Text(
          '¿Seguro que deseas eliminar a ${user.name} (${user.displayHandle})?\n\n'
          'Esta acción revocará su acceso y no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final message = await _repo.deleteUser(user.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
      _loadUsers(silent: true);
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = AdminUsersRepository.extractError(
        e,
        fallback: 'No se pudo eliminar el usuario.',
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red.shade700),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Ocurrió un error al eliminar el usuario.'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    // Salvaguarda de privilegios: nunca mostrar contenido si no es admin.
    if (!CurrentUser.instance.isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Usuarios')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline_rounded, size: 48, color: Colors.red.shade600),
                const SizedBox(height: 12),
                const Text(
                  'Acceso restringido',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  'Esta sección está disponible únicamente para administradores.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final hasFilters = _selectedRole != null || _searchQuery.isNotEmpty;

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainerLowest,
      appBar: AppBar(
        title: const Text('Usuarios'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: (_loading || _refreshing) ? null : () => _loadUsers(silent: true),
            icon: _refreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openUserForm(),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Nuevo usuario'),
      ),
      body: Column(
        children: [
          // Buscador y filtros por rol
          Container(
            color: colorScheme.surface,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: _onSearchChanged,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (v) {
                    _debounce?.cancel();
                    _searchQuery = v.trim();
                    _loadUsers(silent: true);
                  },
                  decoration: InputDecoration(
                    hintText: 'Buscar por nombre, usuario o correo...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            tooltip: 'Limpiar búsqueda',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: _clearSearch,
                          )
                        : null,
                    isDense: true,
                    filled: true,
                    fillColor: colorScheme.surfaceContainerLowest,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: colorScheme.outlineVariant),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: colorScheme.outlineVariant.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _roleFilters.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, index) {
                      final (roleValue, label) = _roleFilters[index];
                      final selected = _selectedRole == roleValue;
                      return ChoiceChip(
                        label: Text(label),
                        selected: selected,
                        onSelected: (_) => _selectRole(roleValue),
                        visualDensity: VisualDensity.compact,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: colorScheme.outlineVariant.withValues(alpha: 0.6)),

          // Contenido principal
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? _ErrorState(message: _error!, onRetry: () => _loadUsers())
                    : RefreshIndicator(
                        onRefresh: () => _loadUsers(silent: true),
                        child: _users.isEmpty
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.all(32),
                                children: [
                                  const SizedBox(height: 48),
                                  Icon(
                                    hasFilters
                                        ? Icons.search_off_rounded
                                        : Icons.group_off_rounded,
                                    size: 52,
                                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    hasFilters
                                        ? 'No se encontraron usuarios con ese filtro.'
                                        : 'No hay usuarios registrados.',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (hasFilters) ...[
                                    const SizedBox(height: 12),
                                    Center(
                                      child: TextButton.icon(
                                        onPressed: _resetFilters,
                                        icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                                        label: const Text('Limpiar filtros'),
                                      ),
                                    ),
                                  ],
                                ],
                              )
                            : ListView.builder(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                                itemCount: _users.length,
                                itemBuilder: (_, index) {
                                  final user = _users[index];
                                  final isSelf = user.id == CurrentUser.instance.id;
                                  return _UserCard(
                                    user: user,
                                    isSelf: isSelf,
                                    onEdit: () => _openUserForm(user: user),
                                    onDelete: isSelf ? null : () => _confirmDelete(user),
                                  );
                                },
                              ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({
    required this.user,
    required this.isSelf,
    required this.onEdit,
    required this.onDelete,
  });

  final AdminUser user;
  final bool isSelf;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;

  static (Color, IconData) _roleVisual(String role) => switch (role) {
        'admin' => (const Color(0xFF15803D), Icons.admin_panel_settings_rounded),
        'conductor' => (Colors.blue.shade700, Icons.directions_bus_rounded),
        'counter' => (Colors.orange.shade800, Icons.point_of_sale_rounded),
        _ => (Colors.grey.shade700, Icons.person_rounded),
      };

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final (roleColor, roleIcon) = _roleVisual(user.role);

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      color: colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isSelf
              ? colorScheme.primary.withValues(alpha: 0.45)
              : colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: roleColor.withValues(alpha: 0.14),
                  foregroundColor: roleColor,
                  child: Text(
                    user.initials,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              user.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (isSelf) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Tú',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.displayHandle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.primary,
                        ),
                      ),
                      if (user.email != null && user.email!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          user.email!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: roleColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(roleIcon, size: 13, color: roleColor),
                      const SizedBox(width: 4),
                      Text(
                        user.roleLabel,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: roleColor,
                        ),
                      ),
                    ],
                  ),
                ),
                if (user.branch != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.store_mall_directory_rounded,
                          size: 13,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            user.branch!.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const Divider(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Editar'),
                ),
                const SizedBox(width: 4),
                Tooltip(
                  message: isSelf ? 'No puedes eliminar tu propia cuenta' : 'Eliminar usuario',
                  child: TextButton.icon(
                    onPressed: onDelete,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: onDelete != null ? Colors.red.shade700 : Colors.grey.shade400,
                    ),
                    label: Text(
                      'Eliminar',
                      style: TextStyle(
                        color: onDelete != null ? Colors.red.shade700 : Colors.grey.shade400,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _UserFormSheet extends StatefulWidget {
  const _UserFormSheet({
    required this.repo,
    required this.branches,
    this.editingUser,
  });

  final AdminUsersRepository repo;
  final List<AdminUserBranch> branches;
  final AdminUser? editingUser;

  @override
  State<_UserFormSheet> createState() => _UserFormSheetState();
}

class _UserFormSheetState extends State<_UserFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _usernameCtrl;
  late final TextEditingController _emailCtrl;
  final _passwordCtrl = TextEditingController();

  late String _role;
  int? _branchId;
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _formError;

  static final _usernameRegex = RegExp(r'^[a-z0-9._-]+$');
  static final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  bool get _isEditing => widget.editingUser != null;
  bool get _isEditingSelf =>
      widget.editingUser != null && widget.editingUser!.id == CurrentUser.instance.id;

  @override
  void initState() {
    super.initState();
    final u = widget.editingUser;
    _nameCtrl = TextEditingController(text: u?.name ?? '');
    _usernameCtrl = TextEditingController(text: u?.username ?? '');
    _emailCtrl = TextEditingController(text: u?.email ?? '');
    _role = u?.role ?? 'conductor';
    _branchId = u?.branchId;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _formError = null);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);

    try {
      final AdminUser result;
      if (_isEditing) {
        final pass = _passwordCtrl.text;
        result = await widget.repo.updateUser(
          widget.editingUser!.id,
          name: _nameCtrl.text,
          username: _usernameCtrl.text,
          email: _emailCtrl.text,
          role: _isEditingSelf ? null : _role,
          branchId: _branchId,
          password: pass.isEmpty ? null : pass,
        );
      } else {
        result = await widget.repo.createUser(
          name: _nameCtrl.text,
          username: _usernameCtrl.text,
          email: _emailCtrl.text,
          password: _passwordCtrl.text,
          role: _role,
          branchId: _branchId,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop(result);
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _formError = AdminUsersRepository.extractError(
          e,
          fallback: _isEditing
              ? 'No se pudo actualizar el usuario.'
              : 'No se pudo crear el usuario.',
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _formError = 'Ocurrió un error inesperado. Verifica tu conexión.';
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    // Asegura que el valor seleccionado exista en las opciones del dropdown.
    final branchOptions = List<AdminUserBranch>.from(widget.branches);
    if (_branchId != null && !branchOptions.any((b) => b.id == _branchId)) {
      final fallbackBranch = widget.editingUser?.branch;
      if (fallbackBranch != null && fallbackBranch.id == _branchId) {
        branchOptions.insert(0, fallbackBranch);
      } else {
        branchOptions.insert(
          0,
          AdminUserBranch(id: _branchId!, name: 'Sucursal #$_branchId'),
        );
      }
    }

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    _isEditing ? Icons.manage_accounts_rounded : Icons.person_add_alt_1_rounded,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _isEditing ? 'Editar usuario' : 'Nuevo usuario',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Nombre completo
              TextFormField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Nombre completo',
                  prefixIcon: Icon(Icons.badge_outlined),
                  border: OutlineInputBorder(),
                  counterText: '',
                ),
                validator: (val) {
                  final v = val?.trim() ?? '';
                  if (v.isEmpty) return 'Ingresa el nombre completo.';
                  if (v.length > 200) return 'Máximo 200 caracteres.';
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Usuario (username)
              TextFormField(
                controller: _usernameCtrl,
                keyboardType: TextInputType.text,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.next,
                maxLength: 60,
                decoration: const InputDecoration(
                  labelText: 'Usuario',
                  hintText: 'Ej. pedro.conductor',
                  helperText: '3 a 60 caracteres en minúsculas: letras, números, . _ -',
                  prefixIcon: Icon(Icons.alternate_email_rounded),
                  border: OutlineInputBorder(),
                  counterText: '',
                ),
                validator: (val) {
                  final v = (val ?? '').trim().toLowerCase();
                  if (v.isEmpty) return 'Ingresa el nombre de usuario.';
                  if (v.length < 3 || v.length > 60) {
                    return 'Debe tener entre 3 y 60 caracteres.';
                  }
                  if (v.contains(' ') || !_usernameRegex.hasMatch(v)) {
                    return 'Solo letras minúsculas, números, punto, guion y guion bajo (sin espacios).';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Correo electrónico (opcional)
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Correo electrónico (opcional)',
                  hintText: 'Ej. usuario@shinhua.pe',
                  prefixIcon: Icon(Icons.mail_outline_rounded),
                  border: OutlineInputBorder(),
                ),
                validator: (val) {
                  final v = val?.trim() ?? '';
                  if (v.isEmpty) return null;
                  if (!_emailRegex.hasMatch(v)) {
                    return 'Ingresa un correo electrónico válido o déjalo vacío.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Rol
              DropdownButtonFormField<String>(
                initialValue: _role,
                decoration: InputDecoration(
                  labelText: 'Rol',
                  prefixIcon: const Icon(Icons.verified_user_outlined),
                  border: const OutlineInputBorder(),
                  helperText: _isEditingSelf ? 'No puedes cambiar tu propio rol.' : null,
                ),
                items: const [
                  DropdownMenuItem(value: 'admin', child: Text('Administrador')),
                  DropdownMenuItem(value: 'conductor', child: Text('Conductor')),
                  DropdownMenuItem(value: 'counter', child: Text('Counter')),
                ],
                onChanged: _isEditingSelf
                    ? null
                    : (val) {
                        if (val != null) setState(() => _role = val);
                      },
              ),
              const SizedBox(height: 14),

              // Sucursal (opcional)
              DropdownButtonFormField<int?>(
                initialValue: _branchId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Sucursal (opcional)',
                  prefixIcon: Icon(Icons.store_mall_directory_outlined),
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('Sin sucursal asignada'),
                  ),
                  ...branchOptions.map(
                    (b) => DropdownMenuItem<int?>(
                      value: b.id,
                      child: Text(
                        b.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: (val) => setState(() => _branchId = val),
              ),
              const SizedBox(height: 14),

              // Contraseña
              TextFormField(
                controller: _passwordCtrl,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) {
                  if (!_submitting) _submit();
                },
                decoration: InputDecoration(
                  labelText: _isEditing ? 'Nueva contraseña (opcional)' : 'Contraseña',
                  hintText: _isEditing
                      ? 'Dejar vacío para no cambiar'
                      : 'Mínimo 8 caracteres',
                  helperText: _isEditing
                      ? 'Dejar vacío para no cambiar. Si ingresas una nueva, se cerrará la sesión del usuario.'
                      : 'Mínimo 8 caracteres.',
                  helperMaxLines: 2,
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                  border: const OutlineInputBorder(),
                ),
                validator: (val) {
                  final v = val ?? '';
                  if (!_isEditing && v.isEmpty) {
                    return 'Ingresa una contraseña de al menos 8 caracteres.';
                  }
                  if (v.isNotEmpty && v.length < 8) {
                    return 'La contraseña debe tener al menos 8 caracteres.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 18),

              if (_formError != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 18,
                        color: colorScheme.onErrorContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _formError!,
                          style: TextStyle(
                            color: colorScheme.onErrorContainer,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _submitting ? null : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: _submitting ? null : _submit,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Colors.white,
                              ),
                            )
                          : Text(_isEditing ? 'Guardar cambios' : 'Crear usuario'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 42, color: Colors.red.shade600),
            const SizedBox(height: 10),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}
