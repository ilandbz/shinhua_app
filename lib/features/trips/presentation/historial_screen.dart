import 'dart:io';
import 'package:dio/dio.dart';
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
      if (!mounted) return;
      setState(() => _tickets = tickets);
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = TicketsRepository.extractError(
          e,
          fallback: 'No se pudo cargar el historial de pasajes.',
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'No se pudo cargar el historial de pasajes.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _anular(Map<String, dynamic> ticket) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AnularTicketDialog(repo: _repo, ticket: ticket),
    );

    if (result == null || !mounted) return;

    final serverMsg = result['message']?.toString().trim();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          (serverMsg != null && serverMsg.isNotEmpty)
              ? serverMsg
              : 'Comprobante anulado correctamente.',
        ),
      ),
    );
    _load();
  }

  Future<void> _compartirPdf(Map<String, dynamic> ticket) async {
    final id = (ticket['id'] as num).toInt();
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
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              TicketsRepository.extractError(
                e,
                fallback: 'No se pudo descargar el comprobante.',
              ),
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo descargar el comprobante.')),
        );
      }
    }
  }

  (Color, String)? _sunatBadge(String? estadoSunat) {
    final normalized = estadoSunat?.trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) return null;
    return switch (normalized) {
      'aceptado' => (Colors.green.shade700, 'SUNAT OK'),
      'pendiente' => (Colors.amber.shade800, 'SUNAT PEND.'),
      'rechazado' => (Colors.red.shade700, 'SUNAT RECH.'),
      'baja_enviada' || 'baja_pendiente' => (Colors.orange.shade800, 'BAJA ENVIADA'),
      'baja_aceptada' => (Colors.red.shade700, 'BAJA SUNAT OK'),
      'baja_rechazada' => (Colors.red.shade900, 'BAJA RECHAZADA'),
      'nc_emitida' || 'nota_credito' => (Colors.deepPurple.shade700, 'NOTA CRÉDITO'),
      'anulado_local' => (Colors.grey.shade700, 'ANUL. LOCAL'),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Reintentar')),
          ]),
        ),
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
          final tieneNumero =
              numeroCompleto != null && numeroCompleto.isNotEmpty && numeroCompleto != 'TICKET';
          final sunatBadge = _sunatBadge(t['estado_sunat']?.toString());
          final motivoAnulacion = t['motivo_anulacion']?.toString().trim();
          final docBaja = t['nota_credito_numero']?.toString().trim() ??
              t['documento_baja']?.toString().trim();

          return Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: badgeColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                tieneNumero ? '$badgeLabel · $numeroCompleto' : badgeLabel,
                                style: TextStyle(
                                  color: badgeColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            if (isAnulado)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade50,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'ANULADO',
                                  style: TextStyle(
                                    color: Colors.red.shade700,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            if (sunatBadge != null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                decoration: BoxDecoration(
                                  color: sunatBadge.$1.withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  sunatBadge.$2,
                                  style: TextStyle(
                                    color: sunatBadge.$1,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'S/ ${_num(t['precio'])}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: isAnulado ? Colors.red.shade700 : null,
                          decoration: isAnulado ? TextDecoration.lineThrough : null,
                        ),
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
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                decoration: isAnulado ? TextDecoration.lineThrough : null,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${t['origen_tramo'] ?? '—'} → ${t['destino_tramo'] ?? '—'}',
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
                          tooltip: 'Anular comprobante',
                          icon: const Icon(Icons.cancel_outlined, color: Colors.red, size: 20),
                          onPressed: () => _anular(t),
                        ),
                    ],
                  ),
                  if (isAnulado &&
                      ((motivoAnulacion != null && motivoAnulacion.isNotEmpty) ||
                          (docBaja != null && docBaja.isNotEmpty))) ...[
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (motivoAnulacion != null && motivoAnulacion.isNotEmpty)
                            Text(
                              'Motivo: $motivoAnulacion',
                              style: TextStyle(fontSize: 11.5, color: Colors.red.shade900),
                            ),
                          if (docBaja != null && docBaja.isNotEmpty)
                            Text(
                              'Doc. anulación: $docBaja',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.red.shade800,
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
        },
      ),
    );
  }

  String _num(dynamic v) => (num.tryParse(v.toString()) ?? 0).toStringAsFixed(2);
}

class _AnularTicketDialog extends StatefulWidget {
  const _AnularTicketDialog({
    required this.repo,
    required this.ticket,
  });

  final TicketsRepository repo;
  final Map<String, dynamic> ticket;

  @override
  State<_AnularTicketDialog> createState() => _AnularTicketDialogState();
}

class _AnularTicketDialogState extends State<_AnularTicketDialog> {
  final _formKey = GlobalKey<FormState>();
  final _motivoCtrl = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _motivoCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);
    try {
      final id = (widget.ticket['id'] as num).toInt();
      final res = await widget.repo.anular(id, _motivoCtrl.text.trim());
      if (!mounted) return;
      Navigator.of(context).pop(res);
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = TicketsRepository.extractError(
          e,
          fallback: 'No se pudo anular el comprobante.',
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Ocurrió un error inesperado al anular el comprobante.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.ticket;
    final tipoDoc = t['tipo_documento']?.toString() ?? 'TICKET_INTERNO';
    final esCpeSunat = tipoDoc == 'BOLETA' || tipoDoc == 'FACTURA';
    final numero = t['numero_completo']?.toString();
    final tieneNumero = numero != null && numero.isNotEmpty && numero != 'TICKET';
    final pasajero = t['nombre_pasajero']?.toString() ?? 'Clientes varios';
    final monto = (num.tryParse(t['precio'].toString()) ?? 0).toStringAsFixed(2);

    return PopScope(
      canPop: !_submitting,
      child: AlertDialog(
        title: Row(
          children: [
            Icon(Icons.cancel_outlined, color: Colors.red.shade700),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                esCpeSunat ? 'Anular comprobante' : 'Anular pasaje',
                style: const TextStyle(fontSize: 18),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tieneNumero ? '$tipoDoc · $numero' : tipoDoc.replaceAll('_', ' '),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$pasajero · S/ $monto',
                        style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
                if (esCpeSunat) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.amber.shade300),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.warning_amber_rounded, size: 18, color: Colors.amber.shade900),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Comprobante electrónico SUNAT: se comunicará la baja o Nota de Crédito correspondiente. Esta acción no se puede deshacer.',
                            style: TextStyle(fontSize: 12, color: Colors.amber.shade900),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                TextFormField(
                  controller: _motivoCtrl,
                  autofocus: true,
                  enabled: !_submitting,
                  maxLines: 2,
                  maxLength: 255,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Motivo de anulación',
                    hintText: 'Ej. Error en datos del pasajero',
                    border: OutlineInputBorder(),
                    counterText: '',
                  ),
                  validator: (val) {
                    final v = val?.trim() ?? '';
                    if (v.length < 5) {
                      return 'Ingresa un motivo claro (mínimo 5 caracteres).';
                    }
                    return null;
                  },
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.error_outline_rounded, size: 18, color: Colors.red.shade700),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _error!,
                            style: TextStyle(fontSize: 12.5, color: Colors.red.shade900),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _submitting ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Text('Confirmar anulación'),
          ),
        ],
      ),
    );
  }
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
  String _searchQuery = '';
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final packages = widget.allData ? await _repo.getAll() : await _repo.getMine();
      if (!mounted) return;
      setState(() => _packages = packages);
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = PackagesRepository.extractError(
          e,
          fallback: 'No se pudo cargar el historial de encomiendas.',
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'No se pudo cargar el historial de encomiendas.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _entregar(Map<String, dynamic> pkg) async {
    try {
      final res = await _repo.deliver((pkg['id'] as num).toInt());
      if (!mounted) return;
      final msg = res['message']?.toString().trim();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            (msg != null && msg.isNotEmpty) ? msg : 'Encomienda marcada como entregada.',
          ),
        ),
      );
      _load();
    } on DioException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            PackagesRepository.extractError(e, fallback: 'No se pudo actualizar la encomienda.'),
          ),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo actualizar la encomienda.')),
      );
    }
  }

  Future<void> _compartirPdf(Map<String, dynamic> pkg) async {
    final id = (pkg['id'] as num?)?.toInt();
    if (id == null) return;
    try {
      final bytes = await _repo.downloadPdf(id);
      final tempDir = await getTemporaryDirectory();
      final numComp = (pkg['numero_completo'] ?? pkg['codigo_guia'] ?? id)
          .toString()
          .replaceAll(RegExp(r'[^a-zA-Z0-9\-_]'), '_');
      final file = File('${tempDir.path}/encomienda_$numComp.pdf');
      await file.writeAsBytes(bytes, flush: true);
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Comprobante de encomienda $numComp',
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo descargar el PDF de la encomienda.')),
      );
    }
  }

  Future<void> _anular(Map<String, dynamic> pkg) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AnularPackageDialog(repo: _repo, pkg: pkg),
    );
    if (result == null || !mounted) return;

    final msg = result['message']?.toString().trim();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          (msg != null && msg.isNotEmpty) ? msg : 'Encomienda anulada correctamente.',
        ),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Reintentar')),
          ]),
        ),
      );
    }
    if (_packages.isEmpty) return const Center(child: Text('Sin encomiendas registradas.'));

    final q = _searchQuery.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _packages
        : _packages.where((p) {
            final hay = [
              p['numero_completo'],
              p['codigo_guia'],
              p['descripcion'],
              p['remitente_nombre'],
              p['destinatario_nombre'],
              p['remitente_documento'],
              p['destinatario_documento'],
            ].whereType<Object>().map((e) => e.toString().toLowerCase()).join(' ');
            return hay.contains(q);
          }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: 'Buscar por guía, boleta, remitente o destinatario...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onChanged: (v) => setState(() => _searchQuery = v),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('No se encontraron encomiendas.'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final p = filtered[index];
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
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        label,
                        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'S/ ${(num.tryParse(p['precio'].toString()) ?? 0).toStringAsFixed(2)}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        decoration: estado == 'anulado' ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                      tooltip: 'Compartir comprobante PDF',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _compartirPdf(p),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  Text(
                    p['descripcion']?.toString() ?? '',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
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
    ),
        ),
      ],
    );
  }
}

class _AnularPackageDialog extends StatefulWidget {
  const _AnularPackageDialog({
    required this.repo,
    required this.pkg,
  });

  final PackagesRepository repo;
  final Map<String, dynamic> pkg;

  @override
  State<_AnularPackageDialog> createState() => _AnularPackageDialogState();
}

class _AnularPackageDialogState extends State<_AnularPackageDialog> {
  final _motivoCtrl = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _motivoCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final tipoDoc = widget.pkg['tipo_documento']?.toString() ?? 'TICKET_INTERNO';
    final esCpeSunat = tipoDoc == 'BOLETA' || tipoDoc == 'FACTURA';
    final motivo = _motivoCtrl.text.trim();
    if (esCpeSunat && motivo.length < 3) {
      setState(() => _error = 'Ingresa un motivo de al menos 3 caracteres para anular el comprobante SUNAT.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final id = (widget.pkg['id'] as num).toInt();
      final res = await widget.repo.anular(id, motivo: _motivoCtrl.text);
      if (!mounted) return;
      Navigator.of(context).pop(res);
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = PackagesRepository.extractError(
          e,
          fallback: 'No se pudo anular la encomienda.',
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Ocurrió un error inesperado al anular la encomienda.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final descripcion = widget.pkg['descripcion']?.toString() ?? 'Encomienda';
    final tipoDoc = widget.pkg['tipo_documento']?.toString() ?? 'TICKET_INTERNO';
    final esCpeSunat = tipoDoc == 'BOLETA' || tipoDoc == 'FACTURA';

    return PopScope(
      canPop: !_submitting,
      child: AlertDialog(
        title: const Text('Anular encomienda'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '¿Seguro que deseas anular "$descripcion"? Esta acción no se puede deshacer.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _motivoCtrl,
                enabled: !_submitting,
                maxLength: 255,
                decoration: InputDecoration(
                  labelText: esCpeSunat
                      ? 'Motivo de anulación (obligatorio, mín. 3 caracteres)'
                      : 'Motivo (opcional)',
                  border: const OutlineInputBorder(),
                  counterText: '',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Text(
                    _error!,
                    style: TextStyle(fontSize: 12.5, color: Colors.red.shade900),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _submitting ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Text('Anular'),
          ),
        ],
      ),
    );
  }
}
