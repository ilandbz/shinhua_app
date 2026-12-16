import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import '../../jornadas/presentation/jornada_tracking_screen.dart';
import '../data/admin_dashboard_repository.dart';

/// Monitoreo de flota en vivo para el administrador (`GET /api/v1/admin/jornadas/activas`).
/// Muestra un mapa OpenStreetMap con todos los vehículos con GPS activo y
/// permite entrar al recorrido completo de cada jornada.
class AdminFlotaVivaScreen extends StatefulWidget {
  const AdminFlotaVivaScreen({super.key});

  @override
  State<AdminFlotaVivaScreen> createState() => _AdminFlotaVivaScreenState();
}

class _AdminFlotaVivaScreenState extends State<AdminFlotaVivaScreen> {
  static const _peruCenter = LatLng(-12.0464, -77.0428); // Lima, fallback si nadie tiene GPS

  final _repo = AdminDashboardRepository();
  final _mapController = MapController();
  Timer? _refreshTimer;

  bool _loading = true;
  bool _refreshing = false;
  String? _error;
  List<JornadaActivaAdmin> _jornadas = [];
  int? _selectedJornadaId;
  DateTime? _actualizadoEn;

  @override
  void initState() {
    super.initState();
    _load();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _load(silent: true),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!mounted) return;
    setState(() {
      if (silent && _jornadas.isNotEmpty) {
        _refreshing = true;
      } else {
        _loading = true;
      }
      if (!silent) _error = null;
    });

    try {
      final list = await _repo.getJornadasActivas();
      if (!mounted) return;
      final eraVacio = _jornadas.isEmpty;
      setState(() {
        _jornadas = list;
        _actualizadoEn = DateTime.now();
        _error = null;
        _loading = false;
        _refreshing = false;
      });

      if (eraVacio) {
        final conGps = list.where((j) => j.tienePosicion).toList();
        if (conGps.isNotEmpty) {
          _focusJornada(conGps.first, zoom: 11);
        }
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = AdminDashboardRepository.extractError(
        e,
        fallback: 'No se pudo cargar la flota en vivo.',
      );
      setState(() {
        if (!silent) _error = msg;
        _loading = false;
        _refreshing = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        if (!silent) _error = 'No se pudo cargar la flota en vivo. Verifica tu conexión.';
        _loading = false;
        _refreshing = false;
      });
    }
  }

  void _focusJornada(JornadaActivaAdmin j, {double zoom = 14}) {
    setState(() => _selectedJornadaId = j.id);
    if (!j.tienePosicion) return;
    try {
      _mapController.move(LatLng(j.lat!, j.lng!), zoom);
    } catch (_) {
      // El mapa puede aún no haber completado su primer frame.
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final conPosicion = _jornadas.where((j) => j.tienePosicion).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Flota en vivo'),
        actions: [
          IconButton(
            tooltip: 'Actualizar ubicaciones',
            onPressed: (_loading || _refreshing) ? null : () => _load(silent: true),
            icon: _refreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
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
                        FilledButton(onPressed: () => _load(), child: const Text('Reintentar')),
                      ],
                    ),
                  ),
                )
              : _jornadas.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.directions_bus_outlined, size: 52, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            const Text(
                              'No hay jornadas activas',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Cuando un conductor inicie su jornada, aparecerá aquí en tiempo real.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                            const SizedBox(height: 16),
                            OutlinedButton.icon(
                              onPressed: () => _load(),
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Actualizar'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : Column(
                      children: [
                        // Mapa superior con todas las unidades con GPS
                        SizedBox(
                          height: 290,
                          child: Stack(
                            children: [
                              FlutterMap(
                                mapController: _mapController,
                                options: MapOptions(
                                  initialCenter: conPosicion.isNotEmpty
                                      ? LatLng(conPosicion.first.lat!, conPosicion.first.lng!)
                                      : _peruCenter,
                                  initialZoom: conPosicion.isNotEmpty ? 11 : 6,
                                ),
                                children: [
                                  TileLayer(
                                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                    userAgentPackageName: 'pe.shinhua.shinhua_app',
                                  ),
                                  MarkerLayer(
                                    markers: conPosicion.map((j) {
                                      final selected = j.id == _selectedJornadaId;
                                      return Marker(
                                        point: LatLng(j.lat!, j.lng!),
                                        width: 90,
                                        height: 54,
                                        child: GestureDetector(
                                          onTap: () => _focusJornada(j),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: selected ? colorScheme.primary : const Color(0xFF1B3A5C),
                                                  borderRadius: BorderRadius.circular(6),
                                                  boxShadow: const [
                                                    BoxShadow(color: Colors.black26, blurRadius: 4),
                                                  ],
                                                ),
                                                child: Text(
                                                  j.placa,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                              Icon(
                                                Icons.directions_bus_filled_rounded,
                                                color: selected ? colorScheme.primary : Colors.blue.shade700,
                                                size: selected ? 30 : 26,
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ],
                              ),
                              Positioned(
                                top: 10,
                                left: 10,
                                right: 10,
                                child: Card(
                                  elevation: 2,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    child: Row(
                                      children: [
                                        Icon(Icons.sensors_rounded, size: 18, color: colorScheme.primary),
                                        const SizedBox(width: 8),
                                        Text(
                                          '${_jornadas.length} activa${_jornadas.length == 1 ? '' : 's'} · ${conPosicion.length} con GPS',
                                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                        ),
                                        const Spacer(),
                                        if (_actualizadoEn != null)
                                          Text(
                                            DateFormat('HH:mm:ss').format(_actualizadoEn!),
                                            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Lista de unidades activas
                        Expanded(
                          child: RefreshIndicator(
                            onRefresh: () => _load(silent: true),
                            child: ListView.builder(
                              padding: const EdgeInsets.all(12),
                              itemCount: _jornadas.length,
                              itemBuilder: (context, index) {
                                final j = _jornadas[index];
                                final selected = j.id == _selectedJornadaId;
                                final horaGps = j.registradoEn != null
                                    ? DateFormat('HH:mm').format(j.registradoEn!)
                                    : null;
                                final horaInicio = j.iniciadaEn != null
                                    ? DateFormat('HH:mm').format(j.iniciadaEn!)
                                    : null;

                                return Card(
                                  elevation: 0,
                                  margin: const EdgeInsets.only(bottom: 10),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    side: BorderSide(
                                      color: selected
                                          ? colorScheme.primary
                                          : colorScheme.outlineVariant.withValues(alpha: 0.7),
                                      width: selected ? 1.6 : 1,
                                    ),
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () => _focusJornada(j),
                                    child: Padding(
                                      padding: const EdgeInsets.all(13),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: Colors.blue.shade50,
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  j.placa,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    color: Colors.blue.shade900,
                                                    fontSize: 12.5,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  j.conductorNombre,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 14,
                                                  ),
                                                ),
                                              ),
                                              if (j.velocidadKmh != null)
                                                Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    const Icon(Icons.speed_rounded, size: 15, color: Colors.blue),
                                                    const SizedBox(width: 3),
                                                    Text(
                                                      '${j.velocidadKmh!.toStringAsFixed(0)} km/h',
                                                      style: const TextStyle(
                                                        fontWeight: FontWeight.w600,
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  [
                                                    if (j.marca.isNotEmpty || j.modelo.isNotEmpty)
                                                      '${j.marca} ${j.modelo}'.trim(),
                                                    if (horaInicio != null) 'Inicio: $horaInicio',
                                                    if (horaGps != null)
                                                      'Último GPS: $horaGps'
                                                    else
                                                      'Sin señal GPS aún',
                                                  ].join(' · '),
                                                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.end,
                                            children: [
                                              if (j.tienePosicion)
                                                TextButton.icon(
                                                  onPressed: () => _focusJornada(j, zoom: 15),
                                                  icon: const Icon(Icons.my_location_rounded, size: 16),
                                                  label: const Text('Centrar'),
                                                ),
                                              const SizedBox(width: 6),
                                              FilledButton.tonalIcon(
                                                onPressed: () {
                                                  Navigator.of(context).push(
                                                    MaterialPageRoute(
                                                      builder: (_) => JornadaTrackingScreen(jornadaId: j.id),
                                                    ),
                                                  );
                                                },
                                                icon: const Icon(Icons.route_rounded, size: 16),
                                                label: const Text('Ver recorrido'),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
    );
  }
}
