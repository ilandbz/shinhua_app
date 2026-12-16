import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../data/admin_dashboard_repository.dart';

/// Panel de supervisión de cupos diarios por conductor (`GET /api/v1/admin/conductores/resumen`).
class AdminConductoresResumenScreen extends StatefulWidget {
  const AdminConductoresResumenScreen({super.key});

  @override
  State<AdminConductoresResumenScreen> createState() => _AdminConductoresResumenScreenState();
}

class _AdminConductoresResumenScreenState extends State<AdminConductoresResumenScreen> {
  final _repo = AdminDashboardRepository();
  final _moneyFmt = NumberFormat('#,##0.00');

  bool _loading = true;
  String? _error;
  List<ConductorResumenAdmin> _conductores = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final list = await _repo.getConductoresResumen();
      // Mostrar primero los conductores bloqueados, luego los que están cerca del límite.
      list.sort((a, b) {
        final prioA = !a.puedeVender ? 0 : (a.cercaDelLimite ? 1 : 2);
        final prioB = !b.puedeVender ? 0 : (b.cercaDelLimite ? 1 : 2);
        if (prioA != prioB) return prioA.compareTo(prioB);
        return b.montoAcumulado.compareTo(a.montoAcumulado);
      });
      if (!mounted) return;
      setState(() {
        _conductores = list;
        _loading = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = AdminDashboardRepository.extractError(
          e,
          fallback: 'No se pudo cargar el resumen de conductores.',
        );
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudo cargar el resumen de conductores. Verifica tu conexión.';
        _loading = false;
      });
    }
  }

  String _soles(double v) => 'S/ ${_moneyFmt.format(v)}';

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final bloqueados = _conductores.where((c) => !c.puedeVender).length;
    final enAlerta = _conductores.where((c) => c.cercaDelLimite).length;
    final habilitados = _conductores.length - bloqueados;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cupos de conductores'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.cloud_off_rounded, size: 40, color: Colors.red.shade600),
                        const SizedBox(height: 10),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 14),
                        FilledButton(onPressed: _load, child: const Text('Reintentar')),
                      ],
                    ),
                  ),
                )
              : _conductores.isEmpty
                  ? const Center(child: Text('No hay conductores activos registrados.'))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                        padding: const EdgeInsets.all(14),
                        children: [
                          // Resumen superior
                          Row(
                            children: [
                              _SummaryPill(
                                label: 'Habilitados',
                                value: '$habilitados',
                                color: Colors.green.shade700,
                              ),
                              const SizedBox(width: 8),
                              _SummaryPill(
                                label: 'Cerca límite',
                                value: '$enAlerta',
                                color: Colors.amber.shade800,
                              ),
                              const SizedBox(width: 8),
                              _SummaryPill(
                                label: 'Bloqueados',
                                value: '$bloqueados',
                                color: Colors.red.shade700,
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Tarjeta por conductor
                          ..._conductores.map((c) {
                            final Color statusColor;
                            final String statusText;
                            if (!c.puedeVender) {
                              statusColor = Colors.red.shade700;
                              statusText = 'Límite alcanzado';
                            } else if (c.cercaDelLimite) {
                              statusColor = Colors.amber.shade800;
                              statusText = 'Cerca del límite';
                            } else {
                              statusColor = Colors.green.shade700;
                              statusText = 'Autorizado';
                            }

                            return Card(
                              elevation: 0,
                              margin: const EdgeInsets.only(bottom: 10),
                              color: colorScheme.surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(
                                  color: !c.puedeVender
                                      ? Colors.red.shade300
                                      : colorScheme.outlineVariant.withValues(alpha: 0.7),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 18,
                                          backgroundColor: statusColor.withValues(alpha: 0.14),
                                          foregroundColor: statusColor,
                                          child: Text(
                                            c.nombre.isNotEmpty ? c.nombre[0].toUpperCase() : 'C',
                                            style: const TextStyle(fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            c.nombre,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14.5,
                                            ),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: statusColor.withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            statusText,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: statusColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),

                                    // Barra de comprobantes
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Comprobantes (${c.ticketsRestantes} restantes)',
                                          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                                        ),
                                        Text(
                                          '${c.ticketsEmitidos} / ${c.limiteTickets}',
                                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: LinearProgressIndicator(
                                        value: c.ratioTickets,
                                        minHeight: 6,
                                        backgroundColor: colorScheme.surfaceContainerHighest,
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          c.ratioTickets >= 1
                                              ? Colors.red.shade600
                                              : (c.ratioTickets >= 0.8 ? Colors.amber.shade700 : colorScheme.primary),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),

                                    // Barra de monto
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Monto (disp. ${_soles(c.montoDisponible)})',
                                          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                                        ),
                                        Text(
                                          '${_soles(c.montoAcumulado)} / ${_soles(c.limiteMonto)}',
                                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: LinearProgressIndicator(
                                        value: c.ratioMonto,
                                        minHeight: 6,
                                        backgroundColor: colorScheme.surfaceContainerHighest,
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          c.ratioMonto >= 1
                                              ? Colors.red.shade600
                                              : (c.ratioMonto >= 0.8 ? Colors.amber.shade700 : Colors.blue.shade600),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
    );
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
