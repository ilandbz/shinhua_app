import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../data/jornada_repository.dart';

class JornadaTrackingScreen extends StatefulWidget {
  const JornadaTrackingScreen({super.key, required this.jornadaId});

  final int jornadaId;

  @override
  State<JornadaTrackingScreen> createState() => _JornadaTrackingScreenState();
}

class _JornadaTrackingScreenState extends State<JornadaTrackingScreen> {
  final _repo = JornadaRepository();
  final _mapController = MapController();
  Timer? _refreshTimer;

  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _puntos = [];

  @override
  void initState() {
    super.initState();
    _load();
    // Refresca el recorrido cada 20s mientras el conductor sigue en ruta.
    _refreshTimer = Timer.periodic(const Duration(seconds: 20), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final puntos = await _repo.getHistory(widget.jornadaId);
      setState(() {
        _puntos = puntos;
        _error = null;
      });
      if (puntos.isNotEmpty) {
        final last = puntos.last;
        try {
          _mapController.move(LatLng(last['lat'] as double, last['lng'] as double), 14);
        } catch (_) {
          // El mapa puede no estar listo todavía en el primer frame; se
          // ignora, la próxima actualización lo intentará de nuevo.
        }
      }
    } catch (_) {
      if (!silent) setState(() => _error = 'No se pudo cargar el recorrido.');
    } finally {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Seguimiento de la jornada')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: () => _load(), child: const Text('Reintentar')),
                    ],
                  ),
                )
              : _puntos.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'Aún no hay posiciones registradas para esta jornada.\nAparecerán aquí apenas inicies la jornada.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : _buildMap(),
    );
  }

  Widget _buildMap() {
    final points = _puntos.map((p) => LatLng(p['lat'] as double, p['lng'] as double)).toList();
    final last = points.last;
    final first = points.first;

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: last,
            initialZoom: 14,
          ),
          children: [
            TileLayer(
              // OpenStreetMap: gratis, sin API key ni cuenta de Google.
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'pe.shinhua.shinhua_app',
            ),
            PolylineLayer(
              polylines: [
                Polyline(points: points, color: Colors.blue, strokeWidth: 4),
              ],
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: first,
                  width: 36,
                  height: 36,
                  child: const Icon(Icons.trip_origin_rounded, color: Colors.green, size: 30),
                ),
                Marker(
                  point: last,
                  width: 40,
                  height: 40,
                  child: const Icon(Icons.directions_bus_filled_rounded, color: Colors.blue, size: 34),
                ),
              ],
            ),
          ],
        ),
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.speed_rounded, size: 18, color: Colors.blue),
                  const SizedBox(width: 8),
                  Text(
                    _puntos.last['velocidad_kmh'] != null
                        ? '${(_puntos.last['velocidad_kmh'] as num).toStringAsFixed(0)} km/h'
                        : 'Velocidad no disponible',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const Spacer(),
                  Icon(Icons.access_time_rounded, size: 16, color: Colors.grey.shade600),
                  const SizedBox(width: 4),
                  Text(
                    _formatHora(_puntos.last['registrado_en']?.toString()),
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _formatHora(String? iso) {
    if (iso == null) return '—';
    try {
      final dt = DateTime.parse(iso).toLocal();
      return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return '—';
    }
  }
}