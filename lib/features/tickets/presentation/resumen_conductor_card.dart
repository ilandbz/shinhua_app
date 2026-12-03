import 'package:flutter/material.dart';
import '../data/resumen_conductor.dart';
import '../data/tickets_repository.dart';

class ResumenConductorCard extends StatefulWidget {
  const ResumenConductorCard({super.key, this.onRefreshRequested});

  final VoidCallback? onRefreshRequested;

  @override
  State<ResumenConductorCard> createState() => ResumenConductorCardState();
}

class ResumenConductorCardState extends State<ResumenConductorCard> {
  final _ticketsRepo = TicketsRepository();
  ResumenConductor? _resumen;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    cargarResumen();
  }

  Future<void> cargarResumen() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _ticketsRepo.getResumenConductor();
      if (mounted) {
        setState(() {
          _resumen = res;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'No se pudo obtener el cupo diario';
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _resumen == null) {
      return Card(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: const Padding(
          padding: EdgeInsets.all(20),
          child: Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
      );
    }

    if (_error != null && _resumen == null) {
      return Card(
        elevation: 0,
        color: Colors.red.shade50,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.error_outline_rounded, color: Colors.red.shade700),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _error!,
                  style: TextStyle(color: Colors.red.shade900, fontSize: 13),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.refresh_rounded),
                onPressed: cargarResumen,
                tooltip: 'Reintentar',
              ),
            ],
          ),
        ),
      );
    }

    final res = _resumen!;
    final colorScheme = Theme.of(context).colorScheme;
    final bool puedeVender = res.puedeVender;

    return Card(
      elevation: 0,
      color: puedeVender
          ? colorScheme.primaryContainer.withAlpha(90)
          : Colors.amber.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: puedeVender
              ? colorScheme.primary.withAlpha(120)
              : Colors.amber.shade400,
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: puedeVender ? colorScheme.primary : Colors.amber.shade800,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    puedeVender
                        ? Icons.confirmation_number_rounded
                        : Icons.warning_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cupo Diario del Conductor',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: puedeVender
                              ? colorScheme.onPrimaryContainer
                              : Colors.amber.shade900,
                        ),
                      ),
                      Text(
                        puedeVender ? 'Emisión autorizada' : 'Límite alcanzado',
                        style: TextStyle(
                          fontSize: 12,
                          color: puedeVender
                              ? colorScheme.primary
                              : Colors.amber.shade800,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: _loading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded, size: 20),
                  onPressed: _loading ? null : cargarResumen,
                  tooltip: 'Actualizar cupo',
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(200),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Comprobantes restantes:',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                      Text(
                        '${res.ticketsRestantes} / ${res.limiteTickets}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: res.ticketsRestantes > 0 ? Colors.black87 : Colors.red.shade700,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Saldo disponible:',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                      Text(
                        'S/ ${res.montoDisponible.toStringAsFixed(2)} / S/ ${res.limiteMonto.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: res.montoDisponible > 0 ? Colors.black87 : Colors.red.shade700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (!puedeVender) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.orange.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded, color: Colors.orange.shade900, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Has alcanzado tu límite diario de emisión. Las ventas adicionales deben realizarse por ventanilla/counter.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.orange.shade900,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
