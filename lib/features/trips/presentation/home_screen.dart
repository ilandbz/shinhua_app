import 'package:flutter/material.dart';
import '../../../core/auth/current_user.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/presentation/change_password_screen.dart';
import '../../jornadas/presentation/jornada_card.dart';
import '../../packages/presentation/register_package_screen.dart';
import '../../tickets/presentation/resumen_conductor_card.dart';
import '../../tickets/presentation/sell_ticket_screen.dart';
import 'historial_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<ResumenConductorCardState> _resumenKey = GlobalKey<ResumenConductorCardState>();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainerLowest,
      appBar: AppBar(
        title: const Text('Shinhua Transportes'),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'Historial',
            icon: const Icon(Icons.history_rounded),
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const HistorialScreen(allData: false)),
              );
              if (mounted && CurrentUser.instance.isConductor) {
                _resumenKey.currentState?.cargarResumen();
              }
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
              if (CurrentUser.instance.name != null || CurrentUser.instance.displayHandle.isNotEmpty)
                PopupMenuItem<String>(
                  enabled: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        CurrentUser.instance.name ?? CurrentUser.instance.displayHandle,
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
                      ),
                      if (CurrentUser.instance.displayHandle.isNotEmpty)
                        Text(
                          CurrentUser.instance.displayHandle,
                          style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
                        ),
                      Text(
                        CurrentUser.instance.roleLabel,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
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
            // Resumen de cupo diario (exclusivo del conductor)
            if (CurrentUser.instance.isConductor) ...[
              ResumenConductorCard(key: _resumenKey),
              const SizedBox(height: 16),
              const JornadaCard(),
              const SizedBox(height: 20),
            ],
            SizedBox(
              height: 64,
              child: FilledButton.icon(
                onPressed: () async {
                  final vendio = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(builder: (_) => const SellTicketScreen()),
                  );
                  if (vendio == true && CurrentUser.instance.isConductor) {
                    _resumenKey.currentState?.cargarResumen();
                  }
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