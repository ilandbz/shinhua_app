import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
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

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await _packagesRepo.createPackage(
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
      );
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