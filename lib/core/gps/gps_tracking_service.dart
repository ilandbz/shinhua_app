import 'dart:async';
import 'package:geolocator/geolocator.dart';
import '../../features/jornadas/data/jornada_repository.dart';

/// Envía la posición de la jornada activa cada cierto intervalo mientras la
/// app está abierta. No es tracking en segundo plano real (eso requeriría
/// un plugin adicional tipo flutter_background_geolocation con permisos de
/// "ubicación siempre" en Android/iOS) — por ahora cubre el caso de uso
/// principal: el conductor tiene la app abierta durante su turno.
class GpsTrackingService {
  GpsTrackingService._internal();
  static final GpsTrackingService instance = GpsTrackingService._internal();

  final _repo = JornadaRepository();
  Timer? _timer;
  int? _jornadaId;

  bool get isTracking => _timer != null;
  int? get jornadaActivaId => _jornadaId;

  /// Verifica y solicita permisos de ubicación. Devuelve true si quedaron
  /// concedidos (al menos "mientras se usa la app").
  Future<bool> ensurePermission() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) return false;

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return false;

    return permission == LocationPermission.whileInUse || permission == LocationPermission.always;
  }

  /// Empieza a enviar posición cada [interval] mientras dure la jornada.
  void startTracking(int jornadaId, {Duration interval = const Duration(seconds: 30)}) {
    stopTracking(); // por si ya había una jornada trackeándose
    _jornadaId = jornadaId;
    _sendOnce(); // primer envío inmediato
    _timer = Timer.periodic(interval, (_) => _sendOnce());
  }

  void stopTracking() {
    _timer?.cancel();
    _timer = null;
    _jornadaId = null;
  }

  Future<void> _sendOnce() async {
    if (_jornadaId == null) return;
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      await _repo.sendPosition(
        _jornadaId!,
        lat: position.latitude,
        lng: position.longitude,
        velocidadKmh: position.speed * 3.6, // m/s -> km/h
      );
    } catch (_) {
      // Si falla un envío puntual (sin señal GPS, sin red, etc.) no
      // interrumpimos el timer — se reintenta automáticamente en el
      // siguiente ciclo.
    }
  }
}