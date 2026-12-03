import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../packages/data/packages_repository.dart';
import '../../tickets/data/tickets_repository.dart';

class HistorialScreen extends StatelessWidget {
  const HistorialScreen({super.key, required this.allData});

  /// true = admin ve todo lo de la empresa; false = solo lo propio.
  final bool allData;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Historial'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.confirmation_number_rounded), text: 'Pasajes'),
              Tab(icon: Icon(Icons.inventory_2_rounded), text: 'Encomiendas'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _TicketsTab(allData: allData),
            _PackagesTab(allData: allData),
          ],
        ),
      ),
    );
  }
}

class _TicketsTab extends StatefulWidget {
  const _TicketsTab({required this.allData});
  final bool allData;

  @override
  State<_TicketsTab> createState() => _TicketsTabState();
}

class _TicketsTabState extends State<_TicketsTab> {
  final _repo = TicketsRepository();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _tickets = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final tickets = widget.allData ? await _repo.getAll() : await _repo.getMine();
      setState(() => _tickets = tickets);
    } catch (_) {
      setState(() => _error = 'No se pudo cargar el historial de pasajes.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _anular(Map<String, dynamic> ticket) async {
    final motivoCtrl = TextEditingController();
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Anular pasaje'),
        content: TextField(
          controller: motivoCtrl,
          decoration: const InputDecoration(labelText: 'Motivo de anulación', border: OutlineInputBorder()),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Anular'),
          ),
        ],
      ),
    );
    if (confirmado != true) return;
    if (motivoCtrl.text.trim().length < 3) return;

    try {
      await _repo.anular(ticket['id'] as int, motivoCtrl.text.trim());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pasaje anulado.')));
      }
      _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo anular.')));
      }
    }
  }

  Future<void> _compartirPdf(Map<String, dynamic> ticket) async {
    final id = ticket['id'] as int;
    final tipo = ticket['tipo_documento']?.toString() ?? 'TICKET_INTERNO';
    final numero = ticket['numero_completo']?.toString();
    try {
      final bytes = await _repo.downloadPdf(id);
      final tempDir = await getTemporaryDirectory();
      final prefijo = switch (tipo) {
        'FACTURA' => 'factura',
        'BOLETA' => 'boleta',
        _ => 'ticket',
      };
      final sufijo = (numero != null && numero.isNotEmpty && numero != 'TICKET' ? numero : '$id')
          .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
      final file = File('${tempDir.path}/${prefijo}_$sufijo.pdf');
      await file.writeAsBytes(bytes);
      final etiqueta = switch (tipo) {
        'FACTURA' => 'Factura Electrónica',
        'BOLETA' => 'Boleta de Venta Electrónica',
        _ => 'Ticket de Viaje',
      };
      await Share.shareXFiles(
        [XFile(file.path)],
        text: '$etiqueta${numero != null && numero != 'TICKET' ? ' $numero' : ''} - Transportes Shinhua',
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo descargar el comprobante.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!),
          const SizedBox(height: 12),
          FilledButton(onPressed: _load, child: const Text('Reintentar')),
        ]),
      );
    }
    if (_tickets.isEmpty) return const Center(child: Text('Sin pasajes registrados.'));

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _tickets.length,
        itemBuilder: (context, index) {
          final t = _tickets[index];
          final isAnulado = t['estado'] == 'anulado';
          final tipoDoc = t['tipo_documento']?.toString() ?? 'TICKET_INTERNO';
          final numeroCompleto = t['numero_completo']?.toString();
          final (Color badgeColor, String badgeLabel) = switch (tipoDoc) {
            'FACTURA' => (const Color(0xFF1B3A5C), 'FACTURA'),
            'BOLETA' => (Colors.teal.shade700, 'BOLETA'),
            _ => (Colors.grey.shade700, 'TICKET'),
          };
          final tieneNumero = numeroCompleto != null && numeroCompleto.isNotEmpty && numeroCompleto != 'TICKET';

          return Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          tieneNumero ? '$badgeLabel · $numeroCompleto' : badgeLabel,
                          style: TextStyle(color: badgeColor, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                      if (isAnulado) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'ANULADO',
                            style: TextStyle(color: Colors.red.shade700, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                      const Spacer(),
                      Text(
                        'S/ ${_num(t['precio'])}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t['nombre_pasajero']?.toString() ?? 'Clientes varios',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${t['origen_tramo']} → ${t['destino_tramo']}',
                              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Compartir comprobante PDF',
                        icon: const Icon(Icons.share_rounded, size: 20),
                        onPressed: () => _compartirPdf(t),
                      ),
                      if (!isAnulado)
                        IconButton(
                          tooltip: 'Anular',
                          icon: const Icon(Icons.cancel_outlined, color: Colors.red, size: 20),
                          onPressed: () => _anular(t),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  String _num(dynamic v) => (num.tryParse(v.toString()) ?? 0).toStringAsFixed(2);
}

class _PackagesTab extends StatefulWidget {
  const _PackagesTab({required this.allData});
  final bool allData;

  @override
  State<_PackagesTab> createState() => _PackagesTabState();
}

class _PackagesTabState extends State<_PackagesTab> {
  final _repo = PackagesRepository();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _packages = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final packages = widget.allData ? await _repo.getAll() : await _repo.getMine();
      setState(() => _packages = packages);
    } catch (_) {
      setState(() => _error = 'No se pudo cargar el historial de encomiendas.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _entregar(Map<String, dynamic> pkg) async {
    try {
      await _repo.deliver(pkg['id'] as int);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Marcada como entregada.')));
      _load();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo actualizar.')));
    }
  }

  Future<void> _anular(Map<String, dynamic> pkg) async {
    try {
      await _repo.anular(pkg['id'] as int);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Encomienda anulada.')));
      _load();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo anular.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!),
          const SizedBox(height: 12),
          FilledButton(onPressed: _load, child: const Text('Reintentar')),
        ]),
      );
    }
    if (_packages.isEmpty) return const Center(child: Text('Sin encomiendas registradas.'));

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _packages.length,
        itemBuilder: (context, index) {
          final p = _packages[index];
          final estado = p['estado']?.toString() ?? 'en_transito';
          final (Color color, String label) = switch (estado) {
            'entregado' => (Colors.green, 'Entregado'),
            'anulado' => (Colors.red, 'Anulado'),
            _ => (Colors.orange, 'En tránsito'),
          };
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
                      child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                    const Spacer(),
                    Text('S/ ${(num.tryParse(p['precio'].toString()) ?? 0).toStringAsFixed(2)}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ]),
                  const SizedBox(height: 8),
                  Text(p['descripcion']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text('${p['origen'] ?? '—'} → ${p['destino'] ?? '—'}'),
                  Text('De: ${p['remitente_nombre'] ?? '—'} → Para: ${p['destinatario_nombre'] ?? '—'}'),
                  if (estado == 'en_transito') ...[
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _anular(p),
                          icon: const Icon(Icons.cancel_outlined, size: 18, color: Colors.red),
                          label: const Text('Anular', style: TextStyle(color: Colors.red)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _entregar(p),
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: const Text('Entregar'),
                        ),
                      ),
                    ]),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}