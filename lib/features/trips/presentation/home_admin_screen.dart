import 'package:flutter/material.dart';
import '../../../core/auth/current_user.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/presentation/change_password_screen.dart';
import '../../lugares/presentation/lugares_management_screen.dart';
import '../../packages/presentation/register_package_screen.dart';
import '../../tickets/presentation/sell_ticket_screen.dart';
import 'historial_screen.dart';

class HomeAdminScreen extends StatelessWidget {
  const HomeAdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainerLowest,
      appBar: AppBar(
        title: const Text('Panel administrador'),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'Lugares',
            icon: const Icon(Icons.place_rounded),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const LugaresManagementScreen()),
              );
            },
          ),
          IconButton(
            tooltip: 'Historial',
            icon: const Icon(Icons.history_rounded),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const HistorialScreen(allData: true)),
              );
            },
          ),
          PopupMenuButton<String>(
            tooltip: 'Opciones de usuario',
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (value) async {
              if (value == 'password') {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ChangePasswordScreen()),
                );
              } else if (value == 'logout') {
                await AuthRepository().logout();
                if (context.mounted) {
                  Navigator.of(context).pushReplacementNamed('/login');
                }
              }
            },
            itemBuilder: (ctx) => [
              if (CurrentUser.instance.name != null)
                PopupMenuItem<String>(
                  enabled: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        CurrentUser.instance.name!,
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
                      ),
                      Text(
                        CurrentUser.instance.role ?? 'Administrador',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                      const Divider(),
                    ],
                  ),
                ),
              const PopupMenuItem<String>(
                value: 'password',
                child: Row(
                  children: [
                    Icon(Icons.lock_reset_rounded, size: 20),
                    SizedBox(width: 12),
                    Text('Cambiar contraseña'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout_rounded, size: 20, color: Colors.red),
                    SizedBox(width: 12),
                    Text('Cerrar sesión', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SizedBox(
              height: 64,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SellTicketScreen()),
                  );
                },
                icon: const Icon(Icons.confirmation_number_rounded),
                label: const Text('Vender pasaje', style: TextStyle(fontSize: 16)),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 64,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RegisterPackageScreen()),
                  );
                },
                icon: const Icon(Icons.inventory_2_rounded),
                label: const Text('Registrar encomienda', style: TextStyle(fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}