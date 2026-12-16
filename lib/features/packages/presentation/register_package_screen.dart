import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../lugares/data/lugares_repository.dart';
import '../../tickets/data/consulta_repository.dart';
import '../data/packages_repository.dart';

class RegisterPackageScreen extends StatefulWidget {
  const RegisterPackageScreen({super.key});

  @override
  State<RegisterPackageScreen> createState() => _RegisterPackageScreenState();
}

class _RegisterPackageScreenState extends State<RegisterPackageScreen> {
  final _lugaresRepo = LugaresRepository();
  final _packagesRepo = PackagesRepository();
  final _consultaRepo = ConsultaRepository();

  final _remitenteDocCtrl = TextEditingController();
  final _remitenteNombreCtrl = TextEditingController();
  final _remitenteTelCtrl = TextEditingController();
  final _destinatarioDocCtrl = TextEditingController();
  final _destinatarioNombreCtrl = TextEditingController();
  final _destinatarioTelCtrl = TextEditingController();
  final _descripcionCtrl = TextEditingController();
  final _pesoCtrl = TextEditingController();
  final _bultosCtrl = TextEditingController(text: '1');
  final _precioCtrl = TextEditingController();

  bool _loadingLugares = true;
  List<Map<String, dynamic>> _lugares = [];
  int? _origenId;
  int? _destinoId;

  String _estadoPago = 'por_cobrar';
  String _tipoDocumento = 'TICKET_INTERNO';
  DateTime _fechaEmision = DateTime.now();
  bool _submitting = false;
  String? _error;

  bool _buscandoRemitente = false;
  bool? _remitenteEncontrado;
  bool _buscandoDestinatario = false;
  bool? _destinatarioEncontrado;

  @override
  void initState() {
    super.initState();
    _loadLugares();
  }

  Future<void> _seleccionarFechaEmision() async {
    final now = DateTime.now();
    final todayMidnight = DateTime(now.year, now.month, now.day);
    final minDateAllowed = todayMidnight.subtract(const Duration(days: 3));

    final picked = await showDatePicker(
      context: context,
      initialDate: _fechaEmision.isAfter(now) ? now : _fechaEmision,
      firstDate: minDateAllowed,
      lastDate: now,
      helpText: 'SELECCIONAR FECHA DE EMISIÓN',
      cancelText: 'CANCELAR',
      confirmText: 'SELECCIONAR',
    );

    if (picked != null) {
      final nuevaFecha = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _fechaEmision.hour,
        _fechaEmision.minute,
        _fechaEmision.second,
      );
      setState(() => _fechaEmision = nuevaFecha);
    }
  }

  Future<void> _loadLugares() async {
    setState(() => _loadingLugares = true);
    try {
      final data = await _lugaresRepo.getLugares();
      setState(() => _lugares = data);
    } catch (_) {
      setState(() => _error = 'No se pudo cargar la lista de lugares.');
    } finally {
      if (mounted) setState(() => _loadingLugares = false);
    }
  }

  Future<void> _buscarDocumento({
    required TextEditingController docCtrl,
    required TextEditingController nombreCtrl,
    required void Function(bool) setBuscando,
    required void Function(bool?) setEncontrado,
  }) async {
    final doc = docCtrl.text.trim();
    if (doc.length != 8 && doc.length != 11) {
      setState(() => _error = 'El documento debe tener 8 (DNI) u 11 (RUC) dígitos.');
      return;
    }
    setState(() {
      setBuscando(true);
      _error = null;
    });
    try {
      final nombre = await _consultaRepo.buscarNombrePorDocumento(doc);
      setState(() {
        if (nombre != null && nombre.isNotEmpty) {
          nombreCtrl.text = nombre;
          setEncontrado(true);
        } else {
          setEncontrado(false);
        }
      });
    } catch (_) {
      setState(() {
        setEncontrado(false);
        _error = 'No se pudo consultar (sin conexión).';
      });
    } finally {
      if (mounted) setState(() => setBuscando(false));
    }
  }

  Widget _documentoField({
    required TextEditingController controller,
    required TextEditingController nombreCtrl,
    required bool buscando,
    required bool? encontrado,
    required void Function(bool) setBuscando,
    required void Function(bool?) setEncontrado,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          maxLength: 11,
          decoration: InputDecoration(
            labelText: 'DNI o RUC (opcional)',
            border: const OutlineInputBorder(),
            counterText: '',
            suffixIcon: buscando
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : IconButton(
                    icon: const Icon(Icons.search_rounded),
                    onPressed: () => _buscarDocumento(
                      docCtrl: controller,
                      nombreCtrl: nombreCtrl,
                      setBuscando: setBuscando,
                      setEncontrado: setEncontrado,
                    ),
                  ),
          ),
          onChanged: (_) {
            if (encontrado != null) setState(() => setEncontrado(null));
          },
        ),
        if (encontrado == true) ...[
          const SizedBox(height: 4),
          Row(children: [
            Icon(Icons.check_circle_rounded, size: 14, color: Colors.green.shade600),
            const SizedBox(width: 4),
            Text('Encontrado', style: TextStyle(color: Colors.green.shade700, fontSize: 11)),
          ]),
        ] else if (encontrado == false) ...[
          const SizedBox(height: 4),
          Row(children: [
            Icon(Icons.info_outline_rounded, size: 14, color: Colors.orange.shade700),
            const SizedBox(width: 4),
            Text('No encontrado', style: TextStyle(color: Colors.orange.shade800, fontSize: 11)),
          ]),
        ],
      ],
    );
  }

  Future<void> _submit() async {
    if (_origenId == null || _destinoId == null) {
      setState(() => _error = 'Selecciona origen y destino.');
      return;
    }
    if (_origenId == _destinoId) {
      setState(() => _error = 'El origen y el destino no pueden ser el mismo lugar.');
      return;
    }
    if (_descripcionCtrl.text.trim().isEmpty || _bultosCtrl.text.trim().isEmpty || _precioCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Completa descripción, bultos y precio.');
      return;
    }

    final remDoc = _remitenteDocCtrl.text.trim();
    final remNombre = _remitenteNombreCtrl.text.trim();
    if (_tipoDocumento == 'FACTURA') {
      if (!RegExp(r'^\d{11}$').hasMatch(remDoc)) {
        setState(() => _error = 'Para Factura, el documento del remitente debe ser un RUC válido de 11 dígitos.');
        return;
      }
      if (remNombre.isEmpty) {
        setState(() => _error = 'Para Factura, la razón social (nombre del remitente) es obligatoria.');
        return;
      }
    } else if (_tipoDocumento == 'BOLETA' && remDoc.isNotEmpty) {
      if (!RegExp(r'^\d{8}$').hasMatch(remDoc)) {
        setState(() => _error = 'Para Boleta, el DNI del remitente debe tener 8 dígitos.');
        return;
      }
    }

    final now = DateTime.now();
    final todayMidnight = DateTime(now.year, now.month, now.day);
    final minDateAllowed = todayMidnight.subtract(const Duration(days: 3));
    final fechaMidnight = DateTime(_fechaEmision.year, _fechaEmision.month, _fechaEmision.day);

    if (fechaMidnight.isBefore(minDateAllowed)) {
      setState(() => _error = 'SUNAT no permite emitir comprobantes con más de 3 días de retroactividad.');
      return;
    }
    if (fechaMidnight.isAfter(todayMidnight)) {
      setState(() => _error = 'No se puede emitir un comprobante con fecha futura a la actual.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final created = await _packagesRepo.createPackage(
        lugarOrigenId: _origenId!,
        lugarDestinoId: _destinoId!,
        remitenteDocumento: _remitenteDocCtrl.text.trim().isEmpty ? null : _remitenteDocCtrl.text.trim(),
        remitenteNombre: _remitenteNombreCtrl.text.trim().isEmpty ? null : _remitenteNombreCtrl.text.trim(),
        remitenteTelefono: _remitenteTelCtrl.text.trim().isEmpty ? null : _remitenteTelCtrl.text.trim(),
        destinatarioDocumento: _destinatarioDocCtrl.text.trim().isEmpty ? null : _destinatarioDocCtrl.text.trim(),
        destinatarioNombre: _destinatarioNombreCtrl.text.trim().isEmpty ? null : _destinatarioNombreCtrl.text.trim(),
        destinatarioTelefono: _destinatarioTelCtrl.text.trim().isEmpty ? null : _destinatarioTelCtrl.text.trim(),
        descripcion: _descripcionCtrl.text.trim(),
        pesoKg: _pesoCtrl.text.trim().isEmpty ? null : double.tryParse(_pesoCtrl.text.trim()),
        cantidadBultos: int.parse(_bultosCtrl.text.trim()),
        precio: double.parse(_precioCtrl.text.trim()),
        estadoPago: _estadoPago,
        tipoDocumento: _tipoDocumento,
        emitidoEn: _fechaEmision,
      );
      if (!mounted) return;
      await _mostrarResultado(created);
      if (mounted) Navigator.of(context).pop(true);
    } on DioException catch (e) {
      final data = e.response?.data;
      String message = 'No se pudo registrar la encomienda.';
      if (data is Map) {
        if (data['errors'] != null) {
          final errors = Map<String, dynamic>.from(data['errors']);
          message = errors.values.map((v) => (v as List).join(', ')).join(' · ');
        } else if (data['error'] != null) {
          message = data['error'].toString();
        }
      }
      setState(() => _error = message);
    } catch (_) {
      setState(() => _error = 'No se pudo registrar la encomienda. Verifica tu conexión.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _nombreLugar(int? id) {
    if (id == null) return '';
    for (final l in _lugares) {
      if (l['id'] == id) return l['nombre']?.toString() ?? '';
    }
    return '';
  }

  Future<void> _mostrarResultado(Map<String, dynamic> pkg) async {
    final packageId = pkg['id'] as int;
    final numeroCompleto = pkg['numero_completo']?.toString();
    final serie = pkg['serie_cpe']?.toString();
    final correlativo = pkg['correlativo_cpe']?.toString();
    final numeroCpe = (numeroCompleto != null && numeroCompleto.isNotEmpty && numeroCompleto != 'TICKET')
        ? numeroCompleto
        : (serie != null && serie.isNotEmpty && correlativo != null)
            ? '$serie-${correlativo.padLeft(8, '0')}'
            : null;
    final codigo = numeroCpe ?? pkg['codigo']?.toString() ?? '#$packageId';
    final origen = pkg['origen_tramo']?.toString() ?? _nombreLugar(_origenId);
    final destino = pkg['destino_tramo']?.toString() ?? _nombreLugar(_destinoId);
    final precio = (num.tryParse(pkg['precio']?.toString() ?? '') ?? double.tryParse(_precioCtrl.text.trim()) ?? 0).toDouble();
    final bultos = (pkg['cantidad_bultos'] as num?)?.toInt() ?? int.tryParse(_bultosCtrl.text.trim()) ?? 1;
    final estadoPago = pkg['estado_pago']?.toString() ?? _estadoPago;
    final tipoDoc = pkg['tipo_documento']?.toString() ?? _tipoDocumento;
    final telDest = _destinatarioTelCtrl.text.trim();
    final telRem = _remitenteTelCtrl.text.trim();
    final telefono = telDest.isNotEmpty ? telDest : (telRem.isNotEmpty ? telRem : null);

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      builder: (_) => _ResultadoEncomienda(
        codigo: codigo,
        origen: origen,
        destino: destino,
        remitente: _remitenteNombreCtrl.text.trim().isEmpty ? null : _remitenteNombreCtrl.text.trim(),
        destinatario: _destinatarioNombreCtrl.text.trim().isEmpty ? null : _destinatarioNombreCtrl.text.trim(),
        cantidadBultos: bultos,
        precio: precio,
        estadoPago: estadoPago,
        tipoDocumento: tipoDoc,
        telefono: telefono,
        onCompartir: () => _shareComprobante(packageId, codigo: codigo),
      ),
    );
  }

  Future<void> _shareComprobante(int packageId, {String? codigo}) async {
    try {
      final bytes = await _packagesRepo.downloadPdf(packageId);
      final tempDir = await getTemporaryDirectory();
      final sufijo = (codigo ?? '$packageId').replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
      final file = File('${tempDir.path}/encomienda_$sufijo.pdf');
      await file.writeAsBytes(bytes);
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Guía de Encomienda${codigo != null ? ' $codigo' : ''} - Transportes Shinhua',
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo generar el comprobante PDF.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Registrar encomienda')),
      body: _loadingLugares
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                DropdownButtonFormField<int>(
                  initialValue: _origenId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Origen', border: OutlineInputBorder()),
                  items: _lugares.map((l) => DropdownMenuItem<int>(value: l['id'] as int, child: Text(l['nombre'] as String))).toList(),
                  onChanged: (v) => setState(() => _origenId = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _destinoId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Destino', border: OutlineInputBorder()),
                  items: _lugares.map((l) => DropdownMenuItem<int>(value: l['id'] as int, child: Text(l['nombre'] as String))).toList(),
                  onChanged: (v) => setState(() => _destinoId = v),
                ),
                const SizedBox(height: 20),
                Text('Remitente', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                _documentoField(
                  controller: _remitenteDocCtrl,
                  nombreCtrl: _remitenteNombreCtrl,
                  buscando: _buscandoRemitente,
                  encontrado: _remitenteEncontrado,
                  setBuscando: (v) => _buscandoRemitente = v,
                  setEncontrado: (v) => _remitenteEncontrado = v,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _remitenteNombreCtrl,
                  decoration: const InputDecoration(labelText: 'Nombre del remitente', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _remitenteTelCtrl,
                  decoration: const InputDecoration(labelText: 'Teléfono (opcional)', border: OutlineInputBorder()),
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 20),
                Text('Destinatario', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                _documentoField(
                  controller: _destinatarioDocCtrl,
                  nombreCtrl: _destinatarioNombreCtrl,
                  buscando: _buscandoDestinatario,
                  encontrado: _destinatarioEncontrado,
                  setBuscando: (v) => _buscandoDestinatario = v,
                  setEncontrado: (v) => _destinatarioEncontrado = v,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _destinatarioNombreCtrl,
                  decoration: const InputDecoration(labelText: 'Nombre del destinatario', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _destinatarioTelCtrl,
                  decoration: const InputDecoration(labelText: 'Teléfono (opcional)', border: OutlineInputBorder()),
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 20),
                Text('Detalle del envío', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: _descripcionCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Descripción del contenido', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _bultosCtrl,
                      decoration: const InputDecoration(labelText: 'N° de bultos', border: OutlineInputBorder()),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _pesoCtrl,
                      decoration: const InputDecoration(labelText: 'Peso kg (opcional)', border: OutlineInputBorder()),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                TextField(
                  controller: _precioCtrl,
                  decoration: const InputDecoration(labelText: 'Precio (S/)', border: OutlineInputBorder(), prefixText: 'S/ '),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _estadoPago,
                  decoration: const InputDecoration(labelText: 'Estado de pago', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'por_cobrar', child: Text('Por cobrar (en destino)')),
                    DropdownMenuItem(value: 'pagado', child: Text('Pagado')),
                  ],
                  onChanged: (v) => setState(() => _estadoPago = v!),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _tipoDocumento,
                  decoration: const InputDecoration(labelText: 'Tipo de comprobante', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'TICKET_INTERNO', child: Text('Ticket Interno')),
                    DropdownMenuItem(value: 'BOLETA', child: Text('Boleta de Venta')),
                    DropdownMenuItem(value: 'FACTURA', child: Text('Factura')),
                  ],
                  onChanged: (v) => setState(() => _tipoDocumento = v!),
                ),
                const SizedBox(height: 12),
                Builder(builder: (context) {
                  final now = DateTime.now();
                  final isRetroactiva = _fechaEmision.year != now.year ||
                      _fechaEmision.month != now.month ||
                      _fechaEmision.day != now.day;
                  final fechaFormateada = DateFormat('dd/MM/yyyy').format(_fechaEmision);

                  return InkWell(
                    onTap: _seleccionarFechaEmision,
                    borderRadius: BorderRadius.circular(4),
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Fecha de Emisión',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.calendar_today_rounded),
                        suffixIcon: Icon(Icons.edit_calendar_rounded),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            isRetroactiva ? '$fechaFormateada (Retroactiva)' : '$fechaFormateada (Hoy)',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: isRetroactiva ? FontWeight.bold : FontWeight.normal,
                              color: isRetroactiva ? Colors.blue.shade900 : Colors.black87,
                            ),
                          ),
                          if (isRetroactiva)
                            TextButton(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () {
                                setState(() => _fechaEmision = DateTime.now());
                              },
                              child: const Text('Restablecer a hoy', style: TextStyle(fontSize: 12)),
                            ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 20),
                if (_error != null) ...[
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                  const SizedBox(height: 12),
                ],
                SizedBox(
                  height: 50,
                  child: FilledButton(
                    onPressed: _submitting ? null : _submit,
                    child: _submitting
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                        : const Text('Registrar encomienda'),
                  ),
                ),
              ],
            ),
    );
  }
}

class _ResultadoEncomienda extends StatefulWidget {
  const _ResultadoEncomienda({
    required this.codigo,
    required this.origen,
    required this.destino,
    required this.remitente,
    required this.destinatario,
    required this.cantidadBultos,
    required this.precio,
    required this.estadoPago,
    required this.tipoDocumento,
    required this.telefono,
    required this.onCompartir,
  });

  final String codigo;
  final String origen;
  final String destino;
  final String? remitente;
  final String? destinatario;
  final int cantidadBultos;
  final double precio;
  final String estadoPago;
  final String tipoDocumento;
  final String? telefono;
  final Future<void> Function() onCompartir;

  @override
  State<_ResultadoEncomienda> createState() => _ResultadoEncomiendaState();
}

class _ResultadoEncomiendaState extends State<_ResultadoEncomienda> {
  bool _chatAbierto = false;
  bool _compartiendo = false;

  Future<void> _abrirChat() async {
    var numero = widget.telefono!.replaceAll(RegExp(r'[^0-9]'), '');
    if (numero.length == 9) numero = '51$numero';
    final uri = Uri.parse('https://wa.me/$numero');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (mounted) setState(() => _chatAbierto = true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir WhatsApp.')),
        );
      }
    }
  }

  Future<void> _compartir() async {
    setState(() => _compartiendo = true);
    try {
      await widget.onCompartir();
    } finally {
      if (mounted) setState(() => _compartiendo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tieneTelefono = widget.telefono != null;
    final pagado = widget.estadoPago == 'pagado';

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.check_circle_rounded, color: Colors.green.shade600, size: 28),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Encomienda registrada correctamente',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF4F7FA),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF1B3A5C).withValues(alpha: 0.25)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'ENCOMIENDA ${widget.codigo}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.blueGrey.shade100,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              widget.tipoDocumento.replaceAll('_', ' '),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.blueGrey.shade800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: pagado ? Colors.green.shade100 : Colors.orange.shade100,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              pagado ? 'PAGADO' : 'POR COBRAR',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: pagado ? Colors.green.shade800 : Colors.orange.shade900,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('${widget.origen} → ${widget.destino}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  if (widget.remitente != null) ...[
                    const SizedBox(height: 4),
                    Text('Remitente: ${widget.remitente}', style: const TextStyle(fontSize: 13)),
                  ],
                  if (widget.destinatario != null) ...[
                    const SizedBox(height: 2),
                    Text('Destinatario: ${widget.destinatario}', style: const TextStyle(fontSize: 13)),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('${widget.cantidadBultos} bulto(s)', style: const TextStyle(fontSize: 13)),
                      Text(
                        'S/ ${widget.precio.toStringAsFixed(2)}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (tieneTelefono) ...[
              OutlinedButton.icon(
                onPressed: _abrirChat,
                icon: Icon(_chatAbierto ? Icons.check_rounded : Icons.chat_rounded),
                label: Text(_chatAbierto ? 'Chat abierto · Paso 2: Compartir PDF' : 'Paso 1: Abrir chat WhatsApp (${widget.telefono})'),
              ),
              const SizedBox(height: 8),
            ],
            FilledButton.icon(
              onPressed: _compartiendo ? null : _compartir,
              icon: _compartiendo
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.picture_as_pdf_rounded),
              label: Text(tieneTelefono ? 'Paso 2: Compartir PDF' : 'Descargar / Compartir PDF'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      ),
    );
  }
}