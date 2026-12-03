import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/auth/current_user.dart';
import '../../lugares/data/lugares_repository.dart';
import '../data/consulta_repository.dart';
import '../data/resumen_conductor.dart';
import '../data/tickets_repository.dart';

class SellTicketScreen extends StatefulWidget {
  const SellTicketScreen({super.key});

  @override
  State<SellTicketScreen> createState() => _SellTicketScreenState();
}

class _SellTicketScreenState extends State<SellTicketScreen> {
  final _lugaresRepo = LugaresRepository();
  final _ticketsRepo = TicketsRepository();
  final _consultaRepo = ConsultaRepository();

  final _documentoCtrl = TextEditingController();
  final _nombreCtrl = TextEditingController();
  final _telefonoCtrl = TextEditingController();
  final _precioCtrl = TextEditingController();
  final _conceptoCtrl = TextEditingController();

  bool _loadingLugares = true;
  String? _loadError;
  List<Map<String, dynamic>> _lugares = [];

  ResumenConductor? _resumenConductor;
  bool _loadingResumen = false;

  int? _origenId;
  int? _destinoId;
  String _metodoPago = 'efectivo';
  String _tipoDocumento = 'TICKET_INTERNO';
  bool _idaVuelta = false;
  bool _mostrarConcepto = false;
  DateTime _fechaEmision = DateTime.now();

  bool _buscandoDocumento = false;
  bool? _documentoEncontrado;

  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadLugares();
    _precioCtrl.addListener(_onFormInputsChanged);
    _documentoCtrl.addListener(_onDocumentoChanged);
    if (CurrentUser.instance.isConductor) {
      _loadResumenConductor();
    }
  }

  @override
  void dispose() {
    _precioCtrl.removeListener(_onFormInputsChanged);
    _documentoCtrl.removeListener(_onDocumentoChanged);
    _documentoCtrl.dispose();
    _nombreCtrl.dispose();
    _telefonoCtrl.dispose();
    _precioCtrl.dispose();
    _conceptoCtrl.dispose();
    super.dispose();
  }

  void _onFormInputsChanged() {
    setState(() {});
  }

  void _onDocumentoChanged() {
    final doc = _documentoCtrl.text.trim();
    if (_documentoEncontrado != null) {
      _documentoEncontrado = null;
    }
    // Si el usuario ingresa un documento de 11 dígitos que empieza con 20 (RUC empresa),
    // forzar la selección a FACTURA
    if (doc.length == 11 && doc.startsWith('20')) {
      if (_tipoDocumento != 'FACTURA') {
        _tipoDocumento = 'FACTURA';
      }
    }
    setState(() {});
  }

  Future<void> _loadResumenConductor() async {
    setState(() => _loadingResumen = true);
    try {
      final resumen = await _ticketsRepo.getResumenConductor();
      if (mounted) {
        setState(() => _resumenConductor = resumen);
      }
    } catch (_) {
      // Si falla la consulta del resumen, no bloquea toda la pantalla salvo que no haya red
    } finally {
      if (mounted) setState(() => _loadingResumen = false);
    }
  }

  Future<void> _mostrarAlerta({
    required String titulo,
    required String mensaje,
    required String tipo, // 'warning', 'error', 'info'
  }) async {
    IconData icon;
    Color color;
    switch (tipo) {
      case 'warning':
        icon = Icons.warning_amber_rounded;
        color = Colors.amber.shade800;
        break;
      case 'error':
        icon = Icons.error_outline_rounded;
        color = Colors.red.shade700;
        break;
      default:
        icon = Icons.info_outline_rounded;
        color = Colors.blue.shade700;
    }

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(icon, color: color, size: 44),
        title: Text(titulo, textAlign: TextAlign.center),
        content: Text(mensaje, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15)),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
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
      // Mantiene la hora actual o la hora existente si es hoy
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
    setState(() {
      _loadingLugares = true;
      _loadError = null;
    });
    try {
      final data = await _lugaresRepo.getLugares();
      setState(() => _lugares = data);
    } catch (_) {
      setState(() => _loadError = 'No se pudo cargar la lista de lugares.');
    } finally {
      if (mounted) setState(() => _loadingLugares = false);
    }
  }

  Future<void> _buscarDocumento() async {
    final doc = _documentoCtrl.text.trim();
    if (doc.length != 8 && doc.length != 11) {
      setState(() => _error = 'El documento debe tener 8 (DNI) u 11 (RUC) dígitos.');
      return;
    }
    setState(() {
      _buscandoDocumento = true;
      _error = null;
    });
    try {
      final datos = await _consultaRepo.buscarDatosPorDocumento(doc);
      setState(() {
        if (datos != null && datos['nombre'] != null && datos['nombre']!.isNotEmpty) {
          _nombreCtrl.text = datos['nombre']!;
          if (datos['telefono'] != null && datos['telefono']!.isNotEmpty) {
            _telefonoCtrl.text = datos['telefono']!;
          }
          _documentoEncontrado = true;
        } else {
          _nombreCtrl.clear();
          _documentoEncontrado = false;
        }
      });
    } catch (_) {
      setState(() {
        _documentoEncontrado = false;
        _error = 'No se pudo consultar (sin conexión). Puedes continuar escribiendo el nombre manualmente.';
      });
    } finally {
      if (mounted) setState(() => _buscandoDocumento = false);
    }
  }

  Future<void> _submit() async {
    final precio = double.tryParse(_precioCtrl.text.trim()) ?? 0.0;
    final doc = _documentoCtrl.text.trim();
    final nombre = _nombreCtrl.text.trim();

    // 1. Validaciones preventivas en el cliente:
    if (_origenId == null || _destinoId == null) {
      setState(() => _error = 'Selecciona origen y destino.');
      return;
    }
    if (_origenId == _destinoId) {
      setState(() => _error = 'El origen y el destino no pueden ser el mismo lugar.');
      return;
    }
    if (_precioCtrl.text.trim().isEmpty || precio <= 0) {
      setState(() => _error = 'Ingresa un monto válido para el pasaje.');
      return;
    }

    // Validación preventiva de saldo disponible para conductor
    if (CurrentUser.instance.isConductor && _resumenConductor != null) {
      if (!_resumenConductor!.puedeVender) {
        await _mostrarAlerta(
          titulo: 'Límite alcanzado',
          mensaje: 'Has alcanzado tu límite diario de emisión. Las ventas adicionales deben realizarse por ventanilla/counter.',
          tipo: 'warning',
        );
        return;
      }
      if (precio > _resumenConductor!.montoDisponible) {
        setState(() => _error = 'El precio (S/ ${precio.toStringAsFixed(2)}) supera tu saldo disponible (S/ ${_resumenConductor!.montoDisponible.toStringAsFixed(2)}).');
        return;
      }
    }

    // Validación preventiva de FACTURA vs RUC (11 dígitos)
    if (_tipoDocumento == 'FACTURA') {
      if (doc.length != 11) {
        setState(() => _error = 'Para emitir FACTURA es obligatorio ingresar un RUC válido de 11 dígitos.');
        return;
      }
    }

    // Validación preventiva de BOLETA con RUC 20
    if (_tipoDocumento == 'BOLETA' && doc.length == 11 && doc.startsWith('20')) {
      setState(() => _error = 'No se puede emitir BOLETA con un RUC de empresa (inicia con 20). Debe emitir FACTURA.');
      return;
    }

    // Validación preventiva SUNAT: Boleta >= 700.00 requiere DNI y nombre
    if (_tipoDocumento == 'BOLETA' && precio >= 700.0) {
      if (doc.isEmpty || nombre.isEmpty) {
        setState(() => _error = 'Para boletas iguales o mayores a S/ 700.00, SUNAT exige registrar obligatoriamente el DNI y nombre del pasajero.');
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
      final ticket = await _ticketsRepo.sellTicket(
        lugarOrigenId: _origenId!,
        lugarDestinoId: _destinoId!,
        precio: precio,
        dniPasajero: doc.isEmpty ? null : doc,
        nombrePasajero: nombre.isEmpty ? null : nombre,
        telefonoPasajero: _telefonoCtrl.text.trim().isEmpty ? null : _telefonoCtrl.text.trim(),
        metodoPago: _metodoPago,
        tipoDocumento: _tipoDocumento,
        idaVuelta: _idaVuelta,
        concepto: _mostrarConcepto && _conceptoCtrl.text.trim().isNotEmpty ? _conceptoCtrl.text.trim() : null,
        emitidoEn: _fechaEmision,
      );
      if (!mounted) return;
      await _mostrarResultado(ticket);
      if (mounted) Navigator.of(context).pop(true);
    } on DioException catch (e) {
      final data = e.response?.data;
      if (e.response?.statusCode == 422) {
        String errorMsg = 'No se pudo procesar la venta por reglas de negocio.';
        if (data is Map) {
          if (data['error'] != null) {
            errorMsg = data['error'].toString();
          } else if (data['errors'] != null) {
            final errors = Map<String, dynamic>.from(data['errors']);
            errorMsg = errors.values.map((v) => (v as List).join(', ')).join(' · ');
          } else if (data['message'] != null) {
            errorMsg = data['message'].toString();
          }
        }
        setState(() => _error = errorMsg);
        await _mostrarAlerta(
          titulo: 'Atención',
          mensaje: errorMsg,
          tipo: 'warning',
        );
        // Si es conductor, refrescar el resumen para actualizar cupos
        if (CurrentUser.instance.isConductor) {
          _loadResumenConductor();
        }
      } else {
        String message = 'Ocurrió un error inesperado al procesar la venta.';
        if (data is Map && data['message'] != null) {
          message = data['message'].toString();
        }
        setState(() => _error = message);
        await _mostrarAlerta(
          titulo: 'Error',
          mensaje: message,
          tipo: 'error',
        );
      }
    } catch (_) {
      setState(() => _error = 'No se pudo emitir el pasaje. Verifica tu conexión.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _mostrarResultado(Map<String, dynamic> ticket) async {
    final telefono = _telefonoCtrl.text.trim();
    final tipoDoc = ticket['tipo_documento']?.toString() ?? _tipoDocumento;
    final numeroCompleto = ticket['numero_completo']?.toString();
    final serie = ticket['serie_cpe']?.toString();
    final correlativo = ticket['correlativo_cpe']?.toString();
    final numeroDisplay = (numeroCompleto != null && numeroCompleto.isNotEmpty && numeroCompleto != 'TICKET')
        ? numeroCompleto
        : (serie != null && serie.isNotEmpty && correlativo != null)
            ? '$serie-${correlativo.padLeft(8, '0')}'
            : null;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      builder: (_) => _ResultadoVenta(
        tipoDocumento: tipoDoc,
        numeroComprobante: numeroDisplay,
        nombreCliente: ticket['nombre_pasajero']?.toString(),
        documentoCliente: ticket['dni_pasajero']?.toString(),
        origen: ticket['origen_tramo']?.toString() ?? '',
        destino: ticket['destino_tramo']?.toString() ?? '',
        idaVuelta: ticket['ida_vuelta'] == true,
        metodoPago: ticket['metodo_pago']?.toString() ?? _metodoPago,
        precio: (num.tryParse(ticket['precio'].toString()) ?? 0).toDouble(),
        telefono: telefono.isEmpty ? null : telefono,
        onCompartir: () => _shareComprobante(
          ticket['id'] as int,
          tipoDocumento: tipoDoc,
          numeroComprobante: numeroDisplay,
        ),
      ),
    );
  }

  Future<void> _shareComprobante(
    int ticketId, {
    String? tipoDocumento,
    String? numeroComprobante,
  }) async {
    try {
      final bytes = await _ticketsRepo.downloadPdf(ticketId);
      final tempDir = await getTemporaryDirectory();
      final prefijo = switch (tipoDocumento) {
        'FACTURA' => 'factura',
        'BOLETA' => 'boleta',
        _ => 'ticket',
      };
      final sufijo = (numeroComprobante ?? '$ticketId').replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
      final file = File('${tempDir.path}/${prefijo}_$sufijo.pdf');
      await file.writeAsBytes(bytes);
      final etiqueta = switch (tipoDocumento) {
        'FACTURA' => 'Factura Electrónica',
        'BOLETA' => 'Boleta de Venta Electrónica',
        _ => 'Ticket de Viaje',
      };
      await Share.shareXFiles(
        [XFile(file.path)],
        text: '$etiqueta${numeroComprobante != null ? ' $numeroComprobante' : ''} - Transportes Shinhua',
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo generar el comprobante.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final precioParsed = double.tryParse(_precioCtrl.text.trim()) ?? 0.0;
    final docText = _documentoCtrl.text.trim();
    final nombreText = _nombreCtrl.text.trim();

    // Validar exceso de cupo de saldo para el conductor
    final bool superaSaldo = CurrentUser.instance.isConductor &&
        _resumenConductor != null &&
        precioParsed > 0 &&
        precioParsed > _resumenConductor!.montoDisponible;

    // Conductor sin cupos disponibles
    final bool limiteAlcanzado = CurrentUser.instance.isConductor &&
        _resumenConductor != null &&
        !_resumenConductor!.puedeVender;

    // Validación preventiva de tipo de documento vs RUC
    final bool esRucEmpresa = docText.length == 11 && docText.startsWith('20');
    final bool facturaSinRuc = _tipoDocumento == 'FACTURA' && docText.length != 11;

    // Validación preventiva boleta >= 700
    final bool boletaExcedeSinPasajero = _tipoDocumento == 'BOLETA' &&
        precioParsed >= 700.0 &&
        (docText.isEmpty || nombreText.isEmpty);

    final bool botonBloqueado = _submitting ||
        superaSaldo ||
        limiteAlcanzado ||
        facturaSinRuc ||
        (_tipoDocumento == 'BOLETA' && esRucEmpresa) ||
        boletaExcedeSinPasajero;

    return Scaffold(
      appBar: AppBar(title: const Text('Vender pasaje')),
      body: SafeArea(
        child: _loadingLugares
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_loadError!),
                        const SizedBox(height: 12),
                        FilledButton(onPressed: _loadLugares, child: const Text('Reintentar')),
                      ],
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                    children: [
                    // Widget informativo para el conductor
                    if (CurrentUser.instance.isConductor && _resumenConductor != null) ...[
                      Card(
                        elevation: 0,
                        color: _resumenConductor!.puedeVender
                            ? Theme.of(context).colorScheme.primaryContainer.withAlpha(80)
                            : Colors.orange.shade50,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: _resumenConductor!.puedeVender
                                ? Theme.of(context).colorScheme.primary.withAlpha(100)
                                : Colors.orange.shade300,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    _resumenConductor!.puedeVender
                                        ? Icons.account_balance_wallet_outlined
                                        : Icons.warning_amber_rounded,
                                    size: 20,
                                    color: _resumenConductor!.puedeVender
                                        ? Theme.of(context).colorScheme.primary
                                        : Colors.orange.shade800,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Cupo Diario de Emisión',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: _resumenConductor!.puedeVender
                                          ? Theme.of(context).colorScheme.primary
                                          : Colors.orange.shade900,
                                    ),
                                  ),
                                  const Spacer(),
                                  if (_loadingResumen)
                                    const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Comprobantes restantes:',
                                    style: TextStyle(fontSize: 13, color: Colors.grey.shade800),
                                  ),
                                  Text(
                                    '${_resumenConductor!.ticketsRestantes} / ${_resumenConductor!.limiteTickets}',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Saldo disponible:',
                                    style: TextStyle(fontSize: 13, color: Colors.grey.shade800),
                                  ),
                                  Text(
                                    'S/ ${_resumenConductor!.montoDisponible.toStringAsFixed(2)} / S/ ${_resumenConductor!.limiteMonto.toStringAsFixed(2)}',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                ],
                              ),
                              if (!_resumenConductor!.puedeVender) ...[
                                const Divider(height: 16),
                                Text(
                                  'Has alcanzado tu límite diario de emisión. Las ventas adicionales deben realizarse por ventanilla/counter.',
                                  style: TextStyle(fontSize: 12, color: Colors.orange.shade900, fontWeight: FontWeight.w500),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    TextField(
                      controller: _documentoCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 11,
                      decoration: InputDecoration(
                        labelText: 'DNI o RUC del pasajero',
                        border: const OutlineInputBorder(),
                        counterText: '',
                        errorText: facturaSinRuc
                            ? 'Factura requiere RUC de 11 dígitos'
                            : (_tipoDocumento == 'BOLETA' && esRucEmpresa)
                                ? 'No se puede emitir boleta a RUC 20'
                                : null,
                        suffixIcon: _buscandoDocumento
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                              )
                            : IconButton(icon: const Icon(Icons.search_rounded), onPressed: _buscarDocumento),
                      ),
                      onChanged: (_) {
                        if (_documentoEncontrado != null) setState(() => _documentoEncontrado = null);
                      },
                      onSubmitted: (_) => _buscarDocumento(),
                    ),
                    if (_documentoEncontrado == true) ...[
                      const SizedBox(height: 6),
                      Row(children: [
                        Icon(Icons.check_circle_rounded, size: 16, color: Colors.green.shade600),
                        const SizedBox(width: 6),
                        Text('Encontrado', style: TextStyle(color: Colors.green.shade700, fontSize: 12)),
                      ]),
                    ] else if (_documentoEncontrado == false) ...[
                      const SizedBox(height: 6),
                      Row(children: [
                        Icon(Icons.info_outline_rounded, size: 16, color: Colors.orange.shade700),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text('No encontrado. Ingresa el nombre manualmente.',
                              style: TextStyle(color: Colors.orange.shade800, fontSize: 12)),
                        ),
                      ]),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: _nombreCtrl,
                      decoration: InputDecoration(
                        labelText: boletaExcedeSinPasajero
                            ? 'Nombre del pasajero (Obligatorio SUNAT >= S/ 700)'
                            : 'Nombre del pasajero',
                        border: const OutlineInputBorder(),
                        errorText: boletaExcedeSinPasajero && nombreText.isEmpty
                            ? 'Obligatorio para montos >= S/ 700.00'
                            : null,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _telefonoCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Celular / WhatsApp (opcional)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.chat_rounded, size: 20),
                      ),
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 20),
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
                    CheckboxListTile(
                      value: _idaVuelta,
                      onChanged: (v) => setState(() => _idaVuelta = v ?? false),
                      title: const Text('Incluye ida y vuelta'),
                      subtitle: const Text('El monto ingresado será el total del pasaje redondo.'),
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _precioCtrl,
                      decoration: InputDecoration(
                        labelText: 'Monto (S/)',
                        border: const OutlineInputBorder(),
                        prefixText: 'S/ ',
                        errorText: superaSaldo
                            ? 'El precio supera tu saldo disponible (S/ ${_resumenConductor!.montoDisponible.toStringAsFixed(2)})'
                            : null,
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _metodoPago,
                      decoration: const InputDecoration(labelText: 'Método de pago', border: OutlineInputBorder()),
                      items: const [
                        DropdownMenuItem(value: 'efectivo', child: Text('Efectivo')),
                        DropdownMenuItem(value: 'yape', child: Text('Yape')),
                        DropdownMenuItem(value: 'plin', child: Text('Plin')),
                        DropdownMenuItem(value: 'transferencia', child: Text('Transferencia')),
                      ],
                      onChanged: (v) => setState(() => _metodoPago = v!),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _tipoDocumento,
                      decoration: const InputDecoration(labelText: 'Comprobante', border: OutlineInputBorder()),
                      items: [
                        const DropdownMenuItem(value: 'TICKET_INTERNO', child: Text('Ticket interno')),
                        // Si ingresó RUC 20, no se permite Boleta
                        DropdownMenuItem(
                          value: 'BOLETA',
                          enabled: !esRucEmpresa,
                          child: Text(esRucEmpresa ? 'Boleta (No disponible para RUC 20)' : 'Boleta'),
                        ),
                        const DropdownMenuItem(value: 'FACTURA', child: Text('Factura')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setState(() => _tipoDocumento = v);
                        }
                      },
                    ),
                    const SizedBox(height: 12),

                    // Selector de Fecha de Emisión (Permite retroactividad SUNAT hasta 3 días)
                    Builder(builder: (context) {
                      final now = DateTime.now();
                      final isRetroactiva = _fechaEmision.year != now.year ||
                          _fechaEmision.month != now.month ||
                          _fechaEmision.day != now.day;
                      final fechaFormateada = DateFormat('dd/MM/yyyy').format(_fechaEmision);

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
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
                          ),
                          if (isRetroactiva) ...[
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Colors.blue.shade200),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline_rounded, size: 16, color: Colors.blue.shade700),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Emisión con fecha retroactiva permitida por SUNAT (hasta 3 días).',
                                      style: TextStyle(fontSize: 12, color: Colors.blue.shade900),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      );
                    }),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      value: _mostrarConcepto,
                      onChanged: (v) => setState(() => _mostrarConcepto = v),
                      title: const Text('Usar concepto personalizado'),
                      subtitle: const Text('Reemplaza la descripción automática del comprobante.'),
                      contentPadding: EdgeInsets.zero,
                    ),
                    if (_mostrarConcepto) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: _conceptoCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Concepto del comprobante',
                          hintText: 'Ej. Servicio de encomienda especial, alquiler de vehículo, etc.',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    if (_error != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline_rounded, color: Colors.red.shade700, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _error!,
                                style: TextStyle(color: Colors.red.shade900, fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: botonBloqueado ? null : _submit,
                        child: _submitting
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                            : const Text('Emitir pasaje', style: TextStyle(fontSize: 16)),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
      ),
    );
  }
}

/// Bottom sheet de resultado tras emitir un pasaje. Si hay teléfono, guía
/// el flujo real de 2 pasos que requiere WhatsApp para poder elegir un
/// número que no está guardado como contacto:
///   1) Abrir el chat (crea/activa la conversación en WhatsApp, sin archivo)
///   2) Compartir el comprobante (ahora ese chat aparece como reciente
///      dentro del selector de WhatsApp, y se puede elegir con el PDF)
class _ResultadoVenta extends StatefulWidget {
  const _ResultadoVenta({
    required this.tipoDocumento,
    required this.numeroComprobante,
    required this.nombreCliente,
    required this.documentoCliente,
    required this.origen,
    required this.destino,
    required this.idaVuelta,
    required this.metodoPago,
    required this.precio,
    required this.telefono,
    required this.onCompartir,
  });

  final String tipoDocumento;
  final String? numeroComprobante;
  final String? nombreCliente;
  final String? documentoCliente;
  final String origen;
  final String destino;
  final bool idaVuelta;
  final String metodoPago;
  final double precio;
  final String? telefono;
  final Future<void> Function() onCompartir;

  @override
  State<_ResultadoVenta> createState() => _ResultadoVentaState();
}

class _ResultadoVentaState extends State<_ResultadoVenta> {
  bool _chatAbierto = false;

  String get _tituloComprobante => switch (widget.tipoDocumento) {
        'FACTURA' => 'FACTURA ELECTRÓNICA',
        'BOLETA' => 'BOLETA DE VENTA ELECTRÓNICA',
        _ => 'TICKET DE VIAJE',
      };

  Future<void> _abrirChat() async {
    var numero = widget.telefono!.replaceAll(RegExp(r'[^0-9]'), '');
    if (numero.length == 9) numero = '51$numero'; // Perú
    final uri = Uri.parse('https://wa.me/$numero');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      setState(() => _chatAbierto = true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir WhatsApp.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tienePasoDeChat = widget.telefono != null;
    final esFactura = widget.tipoDocumento == 'FACTURA';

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
                  child: Text('Comprobante emitido correctamente', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _tituloComprobante,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1B3A5C),
                      letterSpacing: 0.4,
                    ),
                  ),
                  if (widget.numeroComprobante != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      widget.numeroComprobante!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ],
                  const Divider(height: 18),
                  if (widget.nombreCliente != null && widget.nombreCliente!.isNotEmpty) ...[
                    Text(
                      '${esFactura ? 'Cliente' : 'Pasajero'}: ${widget.nombreCliente}',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    if (widget.documentoCliente != null && widget.documentoCliente!.isNotEmpty)
                      Text(
                        '${widget.documentoCliente!.length == 11 ? 'RUC' : 'DNI'}: ${widget.documentoCliente}',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                      ),
                    const SizedBox(height: 6),
                  ],
                  Text(
                    '${widget.origen} - ${widget.destino}${widget.idaVuelta ? ' (Ida y vuelta)' : ''}',
                    style: const TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Pago: ${widget.metodoPago.toUpperCase()}',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                      ),
                      Text(
                        'S/ ${widget.precio.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: Color(0xFF1B3A5C),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (!tienePasoDeChat) ...[
              SizedBox(
                height: 50,
                child: FilledButton.icon(
                  onPressed: widget.onCompartir,
                  icon: const Icon(Icons.share_rounded),
                  label: const Text('Compartir comprobante'),
                ),
              ),
            ] else ...[
              // Paso 1: abrir/crear el chat con ese número (aunque no esté
              // guardado como contacto).
              SizedBox(
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: _chatAbierto ? null : _abrirChat,
                  icon: Icon(
                    _chatAbierto ? Icons.check_circle_rounded : Icons.chat_rounded,
                    color: Colors.green,
                  ),
                  label: Text(_chatAbierto
                      ? 'Chat abierto con ${widget.telefono}'
                      : '1. Abrir chat de WhatsApp'),
                ),
              ),
              const SizedBox(height: 10),
              // Paso 2: compartir el PDF; ese chat ya aparecerá como reciente.
              SizedBox(
                height: 50,
                child: FilledButton.icon(
                  onPressed: widget.onCompartir,
                  icon: const Icon(Icons.share_rounded),
                  label: const Text('2. Compartir comprobante'),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _chatAbierto
                    ? 'Ahora toca "Compartir" y elige WhatsApp: ese número ya aparecerá en la lista de chats recientes.'
                    : 'Si el número no está guardado en tus contactos, primero abre el chat (paso 1) para que WhatsApp lo reconozca al compartir.',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}