import 'package:flutter/material.dart';
import '../../../core/gps/gps_tracking_service.dart';
import '../../trips/data/catalog_repository.dart';
import '../data/jornada_repository.dart';
import 'jornada_tracking_screen.dart';

class JornadaCard extends StatefulWidget {
  const JornadaCard({super.key});

  @override
  State<JornadaCard> createState() => _JornadaCardState();
}

class _JornadaCardState extends State<JornadaCard> {
  final _repo = JornadaRepository();
  bool _loading = true;
  Map<String, dynamic>? _jornadaActiva;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final jornadas = await _repo.getMyJornadas();
      final activa = jornadas.where((j) => j['estado'] == 'activa');
      setState(() => _jornadaActiva = activa.isNotEmpty ? activa.first : null);

      if (_jornadaActiva != null && !GpsTrackingService.instance.isTracking) {
        GpsTrackingService.instance.startTracking(_jornadaActiva!['id'] as int);
      }
    } catch (_) {
      // silencioso: se puede reintentar con el botón de refrescar
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _iniciarJornada() async {
    final vehicleId = await _pickVehicle();
    if (vehicleId == null) return;

    final tienePermiso = await _ensurePermisoConManejoDeErrores();
    if (!tienePermiso) return;

    try {
      final jornada = await _repo.iniciar(vehicleId: vehicleId);
      GpsTrackingService.instance.startTracking(jornada['id'] as int);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Jornada iniciada. Enviando ubicación.')),
        );
      }
      _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo iniciar la jornada. Intenta de nuevo.')),
        );
      }
    }
  }

  Future<bool> _ensurePermisoConManejoDeErrores() async {
    try {
      final ok = await GpsTrackingService.instance.ensurePermission();
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Se necesita permiso de ubicación. Actívalo en Ajustes.')),
        );
      }
      return ok;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error de permiso de ubicación: $e')),
        );
      }
      return false;
    }
  }

  Future<int?> _pickVehicle() async {
    final catalogRepo = CatalogRepository();
    List<Map<String, dynamic>> vehiculos;
    try {
      vehiculos = await catalogRepo.getVehicles();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo cargar la lista de vehículos.')),
        );
      }
      return null;
    }
    if (!mounted) return null;

    return showDialog<int>(
      context: context,
      builder: (_) => SimpleDialog(
        title: const Text('Selecciona el vehículo'),
        children: vehiculos
            .map((v) => SimpleDialogOption(
                  onPressed: () => Navigator.of(context).pop(v['id'] as int),
                  child: Text('${v['placa']} · ${v['marca']} ${v['modelo']}'),
                ))
            .toList(),
      ),
    );
  }

  Future<void> _cerrarJornada() async {
    if (_jornadaActiva == null) return;
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('¿Cerrar jornada?'),
        content: const Text('Se detendrá el envío de ubicación.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
    if (confirmado != true) return;

    try {
      await _repo.cerrar(_jornadaActiva!['id'] as int);
      GpsTrackingService.instance.stopTracking();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Jornada cerrada.')),
        );
      }
      _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo cerrar la jornada.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final activa = _jornadaActiva;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  activa != null ? Icons.local_shipping_rounded : Icons.pause_circle_outline_rounded,
                  color: activa != null ? Colors.blue : Colors.grey,
                ),
                const SizedBox(width: 8),
                Text(
                  activa != null ? 'Jornada activa · enviando GPS' : 'Sin jornada activa',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
            if (activa != null) ...[
              const SizedBox(height: 8),
              Text('Vehículo: ${activa['vehicle']?['placa'] ?? '—'}'),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => JornadaTrackingScreen(jornadaId: activa['id'] as int),
                          ),
                        );
                      },
                      icon: const Icon(Icons.map_rounded),
                      label: const Text('Ver mapa'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _cerrarJornada,
                      style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
                      icon: const Icon(Icons.stop_rounded),
                      label: const Text('Cerrar'),
                    ),
                  ),
                ],
              ),
            ] else ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _iniciarJornada,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Iniciar jornada'),
                  style: FilledButton.styleFrom(backgroundColor: Colors.blue.shade700),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}