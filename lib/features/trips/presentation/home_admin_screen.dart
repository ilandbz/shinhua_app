import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/auth/current_user.dart';
import '../../admin/data/admin_dashboard_repository.dart';
import '../../admin/presentation/admin_conductores_resumen_screen.dart';
import '../../admin/presentation/admin_flota_viva_screen.dart';
import '../../admin/presentation/admin_users_screen.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/presentation/change_password_screen.dart';
import '../../lugares/presentation/lugares_management_screen.dart';
import '../../packages/presentation/register_package_screen.dart';
import '../../tickets/presentation/sell_ticket_screen.dart';
import 'historial_screen.dart';

class HomeAdminScreen extends StatefulWidget {
  const HomeAdminScreen({super.key});

  @override
  State<HomeAdminScreen> createState() => _HomeAdminScreenState();
}

class _HomeAdminScreenState extends State<HomeAdminScreen> {
  final _dashboardRepo = AdminDashboardRepository();
  final _moneyFmt = NumberFormat('#,##0.00');

  AdminDashboardData? _data;
  DateTime? _fechaSeleccionada; // null = hoy en el servidor (America/Lima)
  bool _loading = true;
  bool _refreshing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (!CurrentUser.instance.isAdmin) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/home');
        }
      });
      return;
    }
    _loadDashboard();
  }

  Future<void> _loadDashboard({bool silent = false}) async {
    if (!mounted) return;
    setState(() {
      if (silent && _data != null) {
        _refreshing = true;
      } else {
        _loading = true;
      }
      _error = null;
    });

    try {
      final result = await _dashboardRepo.loadDashboard(fecha: _fechaSeleccionada);
      if (!mounted) return;
      setState(() {
        _data = result;
        _loading = false;
        _refreshing = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = AdminDashboardRepository.extractError(
          e,
          fallback: 'No se pudo cargar el resumen del panel.',
        );
        _loading = false;
        _refreshing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudo procesar el resumen del panel: $e';
        _loading = false;
        _refreshing = false;
      });
    }
  }

  Future<void> _seleccionarFecha() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _fechaSeleccionada ?? now,
      firstDate: DateTime(2024, 1, 1),
      lastDate: now,
      helpText: 'CONSULTAR FECHA DEL DASHBOARD',
      cancelText: 'CANCELAR',
      confirmText: 'VER FECHA',
    );
    if (picked == null) return;

    final esHoy = picked.year == now.year && picked.month == now.month && picked.day == now.day;
    setState(() => _fechaSeleccionada = esHoy ? null : picked);
    _loadDashboard(silent: true);
  }

  void _restablecerHoy() {
    if (_fechaSeleccionada == null) return;
    setState(() => _fechaSeleccionada = null);
    _loadDashboard(silent: true);
  }

  Future<void> _openAndRefresh(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) {
      _loadDashboard(silent: true);
    }
  }

  String _soles(double amount) => 'S/ ${_moneyFmt.format(amount)}';

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final user = CurrentUser.instance;

    if (!user.isAdmin) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: colorScheme.surfaceContainerLowest,
      appBar: AppBar(
        title: const Text('Panel administrador'),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'Cambiar fecha del reporte',
            onPressed: _loading ? null : _seleccionarFecha,
            icon: Icon(
              Icons.calendar_month_rounded,
              color: _fechaSeleccionada != null ? colorScheme.primary : null,
            ),
          ),
          IconButton(
            tooltip: 'Actualizar dashboard',
            onPressed: (_loading || _refreshing) ? null : () => _loadDashboard(silent: true),
            icon: _refreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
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
              if (user.name != null || user.displayHandle.isNotEmpty)
                PopupMenuItem<String>(
                  enabled: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name ?? 'Usuario',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
                      ),
                      if (user.displayHandle.isNotEmpty)
                        Text(
                          user.displayHandle,
                          style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700, fontWeight: FontWeight.w500),
                        ),
                      if (user.email != null &&
                          user.email!.isNotEmpty &&
                          user.email != user.username)
                        Text(
                          user.email!,
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                        ),
                      Text(
                        user.roleLabel,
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
        child: RefreshIndicator(
          onRefresh: () => _loadDashboard(silent: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              // 1. Perfil del usuario iniciado y su rol
              _UserProfileHeader(
                name: user.name ?? 'Usuario',
                username: user.username,
                email: user.email,
                roleLabel: user.roleLabel,
                initials: user.initials,
                actualizadoEn: _data?.actualizadoEn,
              ),
              const SizedBox(height: 14),

              // 2. Estado de carga / error / contenido del dashboard
              if (_loading && _data == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null && _data == null) ...[
                _DashboardErrorCard(
                  message: _error!,
                  onRetry: () => _loadDashboard(),
                ),
                const SizedBox(height: 18),
                Text(
                  'Acciones rápidas',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 10),
                _QuickActionsGrid(
                  jornadasActivas: 0,
                  onSellTicket: () => _openAndRefresh(const SellTicketScreen()),
                  onRegisterPackage: () => _openAndRefresh(const RegisterPackageScreen()),
                  onFlotaViva: () => _openAndRefresh(const AdminFlotaVivaScreen()),
                  onCuposConductores: () => _openAndRefresh(const AdminConductoresResumenScreen()),
                  onManageUsers: user.isAdmin
                      ? () => _openAndRefresh(const AdminUsersScreen())
                      : null,
                  onManageLugares: () => _openAndRefresh(const LugaresManagementScreen()),
                  onOpenHistorial: () => _openAndRefresh(const HistorialScreen(allData: true)),
                ),
              ]
              else if (_data != null) ...[
                // Alerta de fecha histórica si el admin eligió otro día
                if (_fechaSeleccionada != null) ...[
                  _HistoricalDateBanner(
                    fechaIso: _data!.fecha,
                    onVolverHoy: _restablecerHoy,
                  ),
                  const SizedBox(height: 12),
                ],

                // Alerta SUNAT si hay CPE pendientes o rechazados
                if (_data!.tieneAlertasSunat) ...[
                  _SunatAlertBanner(
                    pendientes: _data!.cpePendientesEnvio,
                    rechazados: _data!.cpeRechazados,
                  ),
                  const SizedBox(height: 12),
                ],

                // 3. Hero card de recaudación + comparativa con ayer
                _RecaudacionHoyCard(
                  data: _data!,
                  esFechaHistorica: _fechaSeleccionada != null,
                  soles: _soles,
                  onTapFecha: _seleccionarFecha,
                ),
                const SizedBox(height: 14),

                // 4. Grid 2x2 de KPIs operativos (con acceso directo a monitoreo)
                _KpiGrid(
                  data: _data!,
                  onTapPasajes: () => _openAndRefresh(const HistorialScreen(allData: true)),
                  onTapFlota: () => _openAndRefresh(const AdminFlotaVivaScreen()),
                  onTapConductores: () => _openAndRefresh(const AdminConductoresResumenScreen()),
                ),
                const SizedBox(height: 18),

                // 5. Accesos rápidos de operación, monitoreo y gestión
                Text(
                  'Acciones rápidas',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 10),
                _QuickActionsGrid(
                  jornadasActivas: _data!.jornadasActivas,
                  onSellTicket: () => _openAndRefresh(const SellTicketScreen()),
                  onRegisterPackage: () => _openAndRefresh(const RegisterPackageScreen()),
                  onFlotaViva: () => _openAndRefresh(const AdminFlotaVivaScreen()),
                  onCuposConductores: () => _openAndRefresh(const AdminConductoresResumenScreen()),
                  onManageUsers: user.isAdmin
                      ? () => _openAndRefresh(const AdminUsersScreen())
                      : null,
                  onManageLugares: () => _openAndRefresh(const LugaresManagementScreen()),
                  onOpenHistorial: () => _openAndRefresh(const HistorialScreen(allData: true)),
                ),
                const SizedBox(height: 18),

                // 6. Desglose por método de pago y comprobantes SUNAT
                _DesgloseVentasCard(
                  data: _data!,
                  esFechaHistorica: _fechaSeleccionada != null,
                  soles: _soles,
                ),
                const SizedBox(height: 18),

                // 7. Actividad reciente de la empresa
                _ActividadRecienteSection(
                  tickets: _data!.ultimosPasajes,
                  soles: _soles,
                  onVerTodo: () => _openAndRefresh(const HistorialScreen(allData: true)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _UserProfileHeader extends StatelessWidget {
  const _UserProfileHeader({
    required this.name,
    required this.username,
    required this.email,
    required this.roleLabel,
    required this.initials,
    required this.actualizadoEn,
  });

  final String name;
  final String username;
  final String? email;
  final String roleLabel;
  final String initials;
  final DateTime? actualizadoEn;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final horaActualizacion =
        actualizadoEn != null ? DateFormat('HH:mm').format(actualizadoEn!) : null;
    final handle = username.isNotEmpty ? '@$username' : (email ?? '');
    final secondaryEmail =
        (email != null && email!.isNotEmpty && email != username) ? email : null;

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: colorScheme.primaryContainer,
              foregroundColor: colorScheme.onPrimaryContainer,
              child: Text(
                initials,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
                  ),
                  if (handle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      secondaryEmail != null ? '$handle · $secondaryEmail' : handle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: colorScheme.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.admin_panel_settings_rounded,
                              size: 13,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              roleLabel,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (horaActualizacion != null) ...[
                        const Spacer(),
                        Icon(Icons.schedule_rounded, size: 13, color: Colors.grey.shade600),
                        const SizedBox(width: 3),
                        Text(
                          'Act. $horaActualizacion',
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoricalDateBanner extends StatelessWidget {
  const _HistoricalDateBanner({
    required this.fechaIso,
    required this.onVolverHoy,
  });

  final String fechaIso;
  final VoidCallback onVolverHoy;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.history_toggle_off_rounded, size: 18, color: Colors.blue.shade800),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Viendo reporte del $fechaIso',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.blue.shade900),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: onVolverHoy,
            child: const Text('Volver a hoy', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class _SunatAlertBanner extends StatelessWidget {
  const _SunatAlertBanner({
    required this.pendientes,
    required this.rechazados,
  });

  final int pendientes;
  final int rechazados;

  @override
  Widget build(BuildContext context) {
    final hayRechazados = rechazados > 0;
    final bg = hayRechazados ? Colors.red.shade50 : Colors.amber.shade50;
    final border = hayRechazados ? Colors.red.shade300 : Colors.amber.shade400;
    final fg = hayRechazados ? Colors.red.shade900 : Colors.amber.shade900;

    final partes = <String>[
      if (rechazados > 0) '$rechazados CPE rechazado${rechazados == 1 ? '' : 's'}',
      if (pendientes > 0) '$pendientes pendiente${pendientes == 1 ? '' : 's'} de envío',
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(
            hayRechazados ? Icons.error_outline_rounded : Icons.warning_amber_rounded,
            size: 20,
            color: fg,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Atención SUNAT: ${partes.join(' · ')}.',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecaudacionHoyCard extends StatelessWidget {
  const _RecaudacionHoyCard({
    required this.data,
    required this.esFechaHistorica,
    required this.soles,
    required this.onTapFecha,
  });

  final AdminDashboardData data;
  final bool esFechaHistorica;
  final String Function(double) soles;
  final VoidCallback onTapFecha;

  @override
  Widget build(BuildContext context) {
    final variacion = data.variacionPorcentualAyer;
    final esPositiva = variacion != null && variacion >= 0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF15803D), Color(0xFF16A34A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF16A34A).withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.analytics_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Text(
                esFechaHistorica ? 'Recaudación del día' : 'Recaudación de hoy',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: onTapFecha,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.calendar_today_rounded, color: Colors.white, size: 11),
                      const SizedBox(width: 4),
                      Text(
                        data.fecha,
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  soles(data.recaudacionTotalHoy),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              if (variacion != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: esPositiva
                        ? Colors.white.withValues(alpha: 0.22)
                        : Colors.red.shade900.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        esPositiva ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                        color: Colors.white,
                        size: 14,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '${esPositiva ? '+' : ''}${variacion.toStringAsFixed(1)}%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Día anterior: ${soles(data.recaudacionTotalAyer)}',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11.5),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pasajes (${data.pasajesEmitidosHoy})',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11.5),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        soles(data.recaudacionPasajesHoy),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, height: 30, color: Colors.white.withValues(alpha: 0.25)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Encom. pagadas (${data.encomiendasRegistradasHoy})',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11.5),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        soles(data.recaudacionEncomiendasHoy),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (data.montoPorCobrarEncomiendas > 0) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.pending_actions_rounded, color: Colors.amber.shade200, size: 15),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Por cobrar en encomiendas en tránsito: ${soles(data.montoPorCobrarEncomiendas)} (${data.encomiendasPorCobrarCount})',
                    style: TextStyle(
                      color: Colors.amber.shade100,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({
    required this.data,
    required this.onTapPasajes,
    required this.onTapFlota,
    required this.onTapConductores,
  });

  final AdminDashboardData data;
  final VoidCallback onTapPasajes;
  final VoidCallback onTapFlota;
  final VoidCallback onTapConductores;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _KpiTile(
                icon: Icons.confirmation_number_rounded,
                color: const Color(0xFF16A34A),
                label: 'Pasajes',
                value: '${data.pasajesEmitidosHoy}',
                subtitle: data.pasajesAnuladosHoy > 0
                    ? '${data.pasajesAnuladosHoy} anulados'
                    : 'Sin anulaciones',
                onTap: onTapPasajes,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiTile(
                icon: Icons.inventory_2_rounded,
                color: Colors.orange.shade700,
                label: 'En tránsito',
                value: '${data.encomiendasEnTransito}',
                subtitle: '${data.encomiendasPorCobrarCount} por cobrar',
                onTap: onTapPasajes,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _KpiTile(
                icon: Icons.directions_bus_rounded,
                color: Colors.blue.shade700,
                label: 'Jornadas en vivo',
                value: '${data.jornadasActivas} / ${data.vehiculosActivos}',
                subtitle: 'En ruta · ver mapa GPS',
                onTap: onTapFlota,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiTile(
                icon: Icons.badge_rounded,
                color: Colors.purple.shade700,
                label: 'Equipo · Lugares',
                value: '${data.conductoresActivos} · ${data.lugaresActivos}',
                subtitle: 'Ver cupos · ${data.lugaresActivos}/${data.lugaresTotal} lug.',
                onTap: onTapConductores,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.65)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, size: 17, color: color),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                value,
                style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionsGrid extends StatelessWidget {
  const _QuickActionsGrid({
    required this.jornadasActivas,
    required this.onSellTicket,
    required this.onRegisterPackage,
    required this.onFlotaViva,
    required this.onCuposConductores,
    this.onManageUsers,
    required this.onManageLugares,
    required this.onOpenHistorial,
  });

  final int jornadasActivas;
  final VoidCallback onSellTicket;
  final VoidCallback onRegisterPackage;
  final VoidCallback onFlotaViva;
  final VoidCallback onCuposConductores;
  final VoidCallback? onManageUsers;
  final VoidCallback onManageLugares;
  final VoidCallback onOpenHistorial;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 52,
                child: FilledButton.icon(
                  onPressed: onSellTicket,
                  icon: const Icon(Icons.confirmation_number_rounded, size: 19),
                  label: const Text('Vender pasaje'),
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: onRegisterPackage,
                  icon: const Icon(Icons.inventory_2_rounded, size: 19),
                  label: const Text('Encomienda'),
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 48,
                child: FilledButton.tonalIcon(
                  onPressed: onFlotaViva,
                  icon: const Icon(Icons.map_rounded, size: 18),
                  label: Text(jornadasActivas > 0 ? 'Flota ($jornadasActivas)' : 'Flota en vivo'),
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 48,
                child: FilledButton.tonalIcon(
                  onPressed: onCuposConductores,
                  icon: const Icon(Icons.people_alt_rounded, size: 18),
                  label: const Text('Cupos'),
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (onManageUsers != null) ...[
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: FilledButton.tonalIcon(
                    onPressed: onManageUsers,
                    icon: const Icon(Icons.group_rounded, size: 18),
                    label: const Text('Usuarios'),
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: onManageLugares,
                    icon: const Icon(Icons.place_rounded, size: 18),
                    label: const Text('Lugares'),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              onPressed: onOpenHistorial,
              icon: const Icon(Icons.history_rounded, size: 18),
              label: const Text('Historial global'),
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ] else
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: onManageLugares,
                    icon: const Icon(Icons.place_rounded, size: 18),
                    label: const Text('Lugares'),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: onOpenHistorial,
                    icon: const Icon(Icons.history_rounded, size: 18),
                    label: const Text('Historial global'),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _DesgloseVentasCard extends StatelessWidget {
  const _DesgloseVentasCard({
    required this.data,
    required this.esFechaHistorica,
    required this.soles,
  });

  final AdminDashboardData data;
  final bool esFechaHistorica;
  final String Function(double) soles;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final totalPasajes = data.recaudacionPasajesHoy;

    final metodos = [
      ('efectivo', 'Efectivo', Colors.green.shade700),
      ('yape', 'Yape', const Color(0xFF742284)),
      ('plin', 'Plin', const Color(0xFF00B4D8)),
      ('transferencia', 'Transferencia', Colors.blueGrey.shade700),
    ];

    final comprobantes = [
      ('BOLETA', 'Boletas', Colors.teal.shade700),
      ('FACTURA', 'Facturas', const Color(0xFF1B3A5C)),
      ('TICKET_INTERNO', 'Tickets', Colors.grey.shade700),
    ];

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.65)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              esFechaHistorica ? 'Desglose de pasajes (${data.fecha})' : 'Desglose de pasajes de hoy',
              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            ...metodos.map((m) {
              final monto = data.porMetodoPagoHoy[m.$1] ?? 0.0;
              final ratio = totalPasajes > 0 ? (monto / totalPasajes).clamp(0.0, 1.0) : 0.0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(m.$2, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500)),
                        Text(
                          soles(monto),
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 6,
                        backgroundColor: colorScheme.surfaceContainerHighest,
                        valueColor: AlwaysStoppedAnimation<Color>(m.$3),
                      ),
                    ),
                  ],
                ),
              );
            }),
            const Divider(height: 20),
            Text(
              'Comprobantes SUNAT emitidos',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: comprobantes.map((c) {
                final count = data.conteoComprobantesHoy[c.$1] ?? 0;
                final monto = data.montoComprobantesHoy[c.$1] ?? 0.0;
                return Expanded(
                  child: Container(
                    margin: EdgeInsets.only(right: c.$1 == 'TICKET_INTERNO' ? 0 : 8),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                    decoration: BoxDecoration(
                      color: c.$3.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      children: [
                        Text(
                          c.$2,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: c.$3),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$count',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: c.$3),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          soles(monto),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 10.5, color: Colors.grey.shade700),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActividadRecienteSection extends StatelessWidget {
  const _ActividadRecienteSection({
    required this.tickets,
    required this.soles,
    required this.onVerTodo,
  });

  final List<Map<String, dynamic>> tickets;
  final String Function(double) soles;
  final VoidCallback onVerTodo;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Últimos pasajes emitidos',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurfaceVariant,
                  ),
            ),
            const Spacer(),
            TextButton(
              onPressed: onVerTodo,
              child: const Text('Ver todo'),
            ),
          ],
        ),
        if (tickets.isEmpty)
          Card(
            elevation: 0,
            margin: EdgeInsets.zero,
            color: colorScheme.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.65)),
            ),
            child: const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: Text('Sin pasajes registrados para esta fecha.')),
            ),
          )
        else
          Card(
            elevation: 0,
            margin: EdgeInsets.zero,
            color: colorScheme.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.65)),
            ),
            child: Column(
              children: List.generate(tickets.length, (i) {
                final t = tickets[i];
                final isAnulado = t['estado'] == 'anulado';
                final tipoDoc = t['tipo_documento']?.toString() ?? 'TICKET_INTERNO';
                final precio = (num.tryParse(t['precio'].toString()) ?? 0).toDouble();
                final (Color badgeColor, String badgeLabel) = switch (tipoDoc) {
                  'FACTURA' => (const Color(0xFF1B3A5C), 'FAC'),
                  'BOLETA' => (Colors.teal.shade700, 'BOL'),
                  _ => (Colors.grey.shade700, 'TKT'),
                };

                return Column(
                  children: [
                    ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                      leading: Container(
                        width: 40,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: (isAnulado ? Colors.red : badgeColor).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isAnulado ? 'ANU' : badgeLabel,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: isAnulado ? Colors.red.shade700 : badgeColor,
                          ),
                        ),
                      ),
                      title: Text(
                        t['nombre_pasajero']?.toString() ?? 'Clientes varios',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                          decoration: isAnulado ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      subtitle: Text(
                        '${t['origen_tramo'] ?? '—'} → ${t['destino_tramo'] ?? '—'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                      trailing: Text(
                        soles(precio),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                          color: isAnulado ? Colors.red.shade700 : colorScheme.onSurface,
                        ),
                      ),
                    ),
                    if (i < tickets.length - 1) const Divider(height: 1, indent: 14, endIndent: 14),
                  ],
                );
              }),
            ),
          ),
      ],
    );
  }
}

class _DashboardErrorCard extends StatelessWidget {
  const _DashboardErrorCard({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.red.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.red.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(Icons.cloud_off_rounded, color: Colors.red.shade700, size: 36),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.red.shade900, fontSize: 13.5),
            ),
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
