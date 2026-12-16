import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import '../../../core/api/api_client.dart';

/// Modelo consolidado para `GET /api/v1/admin/dashboard`.
class AdminDashboardData {
  const AdminDashboardData({
    required this.fecha,
    required this.recaudacionTotalHoy,
    required this.recaudacionPasajesHoy,
    required this.recaudacionEncomiendasHoy,
    required this.pasajesEmitidosHoy,
    required this.pasajesAnuladosHoy,
    required this.encomiendasRegistradasHoy,
    required this.encomiendasEnTransito,
    required this.encomiendasPorCobrarCount,
    required this.montoPorCobrarEncomiendas,
    required this.recaudacionTotalAyer,
    required this.variacionPorcentualAyer,
    required this.vehiculosActivos,
    required this.jornadasActivas,
    required this.conductoresActivos,
    required this.lugaresActivos,
    required this.lugaresTotal,
    required this.porMetodoPagoHoy,
    required this.conteoComprobantesHoy,
    required this.montoComprobantesHoy,
    required this.cpePendientesEnvio,
    required this.cpeRechazados,
    required this.ultimosPasajes,
    required this.actualizadoEn,
  });

  final String fecha;

  final double recaudacionTotalHoy;
  final double recaudacionPasajesHoy;
  final double recaudacionEncomiendasHoy;

  final int pasajesEmitidosHoy;
  final int pasajesAnuladosHoy;

  final int encomiendasRegistradasHoy;
  final int encomiendasEnTransito;
  final int encomiendasPorCobrarCount;
  final double montoPorCobrarEncomiendas;

  final double recaudacionTotalAyer;
  final double? variacionPorcentualAyer;

  final int vehiculosActivos;
  final int jornadasActivas;
  final int conductoresActivos;
  final int lugaresActivos;
  final int lugaresTotal;

  final Map<String, double> porMetodoPagoHoy;
  final Map<String, int> conteoComprobantesHoy;
  final Map<String, double> montoComprobantesHoy;

  final int cpePendientesEnvio;
  final int cpeRechazados;

  final List<Map<String, dynamic>> ultimosPasajes;
  final DateTime actualizadoEn;

  bool get tieneAlertasSunat => cpePendientesEnvio > 0 || cpeRechazados > 0;

  factory AdminDashboardData.fromJson(Map<String, dynamic> json) {
    final resumen = _asMap(json['resumen_hoy']);
    final comparativa = _asMap(json['comparativa_ayer']);
    final operacion = _asMap(json['operacion']);
    final metodosRaw = _asMap(json['por_metodo_pago']);
    final docsRaw = _asMap(json['por_tipo_documento']);
    final sunat = _asMap(json['sunat_pendientes']);

    final porMetodoPago = <String, double>{
      'efectivo': _toDouble(metodosRaw['efectivo']),
      'yape': _toDouble(metodosRaw['yape']),
      'plin': _toDouble(metodosRaw['plin']),
      'transferencia': _toDouble(metodosRaw['transferencia']),
    };

    final conteoComprobantes = <String, int>{};
    final montoComprobantes = <String, double>{};
    for (final tipo in ['BOLETA', 'FACTURA', 'TICKET_INTERNO']) {
      final entry = _asMap(docsRaw[tipo]);
      conteoComprobantes[tipo] = _toInt(entry['cantidad']);
      montoComprobantes[tipo] = _toDouble(entry['monto']);
    }

    final ultimosRaw = json['ultimos_pasajes'];
    final ultimosPasajes = ultimosRaw is List
        ? ultimosRaw
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : <Map<String, dynamic>>[];

    final variacionRaw = comparativa['variacion_porcentual'];

    return AdminDashboardData(
      fecha: json['fecha']?.toString() ?? DateFormat('yyyy-MM-dd').format(DateTime.now()),
      recaudacionTotalHoy: _toDouble(resumen['recaudacion_total']),
      recaudacionPasajesHoy: _toDouble(resumen['recaudacion_pasajes']),
      recaudacionEncomiendasHoy: _toDouble(resumen['recaudacion_encomiendas_pagadas']),
      pasajesEmitidosHoy: _toInt(resumen['pasajes_emitidos']),
      pasajesAnuladosHoy: _toInt(resumen['pasajes_anulados']),
      encomiendasRegistradasHoy: _toInt(resumen['encomiendas_registradas']),
      encomiendasEnTransito: _toInt(resumen['encomiendas_en_transito']),
      encomiendasPorCobrarCount: _toInt(resumen['encomiendas_por_cobrar_cantidad']),
      montoPorCobrarEncomiendas: _toDouble(resumen['encomiendas_por_cobrar_monto']),
      recaudacionTotalAyer: _toDouble(comparativa['recaudacion_total_ayer']),
      variacionPorcentualAyer: variacionRaw == null ? null : _toDouble(variacionRaw),
      vehiculosActivos: _toInt(operacion['vehiculos_activos']),
      jornadasActivas: _toInt(operacion['jornadas_activas']),
      conductoresActivos: _toInt(operacion['conductores_activos']),
      lugaresActivos: _toInt(operacion['lugares_activos']),
      lugaresTotal: _toInt(operacion['lugares_total']),
      porMetodoPagoHoy: porMetodoPago,
      conteoComprobantesHoy: conteoComprobantes,
      montoComprobantesHoy: montoComprobantes,
      cpePendientesEnvio: _toInt(sunat['cpe_pendientes_envio']),
      cpeRechazados: _toInt(sunat['cpe_rechazados']),
      ultimosPasajes: ultimosPasajes,
      actualizadoEn: DateTime.now(),
    );
  }
}

/// Modelo para cada elemento de `GET /api/v1/admin/jornadas/activas`.
class JornadaActivaAdmin {
  const JornadaActivaAdmin({
    required this.id,
    required this.conductorId,
    required this.conductorNombre,
    required this.vehicleId,
    required this.placa,
    required this.marca,
    required this.modelo,
    this.iniciadaEn,
    this.lat,
    this.lng,
    this.velocidadKmh,
    this.registradoEn,
  });

  final int id;
  final int? conductorId;
  final String conductorNombre;
  final int? vehicleId;
  final String placa;
  final String marca;
  final String modelo;
  final DateTime? iniciadaEn;
  final double? lat;
  final double? lng;
  final double? velocidadKmh;
  final DateTime? registradoEn;

  bool get tienePosicion => lat != null && lng != null;

  String get vehiculoDescripcion {
    final detalle = '$marca $modelo'.trim();
    return detalle.isEmpty ? placa : '$placa · $detalle';
  }

  factory JornadaActivaAdmin.fromJson(Map<String, dynamic> json) {
    final conductor = _asMap(json['conductor']);
    final vehicle = _asMap(json['vehicle']);
    final ultimaPos = _asMap(json['ultima_posicion']);

    return JornadaActivaAdmin(
      id: _toInt(json['id']),
      conductorId: _toNullableInt(conductor['id'] ?? json['conductor_id']),
      conductorNombre: conductor['name']?.toString() ??
          conductor['nombre']?.toString() ??
          json['conductor_nombre']?.toString() ??
          'Sin conductor',
      vehicleId: _toNullableInt(vehicle['id'] ?? json['vehicle_id']),
      placa: vehicle['placa']?.toString() ?? json['placa']?.toString() ?? '—',
      marca: vehicle['marca']?.toString() ?? '',
      modelo: vehicle['modelo']?.toString() ?? '',
      iniciadaEn: _parseDate(json['iniciada_en'] ?? json['created_at']),
      lat: _toNullableDouble(ultimaPos['lat']),
      lng: _toNullableDouble(ultimaPos['lng']),
      velocidadKmh: _toNullableDouble(ultimaPos['velocidad_kmh']),
      registradoEn: _parseDate(ultimaPos['registrado_en']),
    );
  }
}

/// Modelo para cada elemento de `GET /api/v1/admin/conductores/resumen`.
class ConductorResumenAdmin {
  const ConductorResumenAdmin({
    required this.conductorId,
    required this.nombre,
    required this.ticketsEmitidos,
    required this.ticketsRestantes,
    required this.limiteTickets,
    required this.montoAcumulado,
    required this.montoDisponible,
    required this.limiteMonto,
    required this.puedeVender,
  });

  final int conductorId;
  final String nombre;
  final int ticketsEmitidos;
  final int ticketsRestantes;
  final int limiteTickets;
  final double montoAcumulado;
  final double montoDisponible;
  final double limiteMonto;
  final bool puedeVender;

  double get ratioTickets =>
      limiteTickets > 0 ? (ticketsEmitidos / limiteTickets).clamp(0.0, 1.0) : 0.0;

  double get ratioMonto =>
      limiteMonto > 0 ? (montoAcumulado / limiteMonto).clamp(0.0, 1.0) : 0.0;

  bool get cercaDelLimite => puedeVender && (ratioTickets >= 0.8 || ratioMonto >= 0.8);

  factory ConductorResumenAdmin.fromJson(Map<String, dynamic> json) {
    return ConductorResumenAdmin(
      conductorId: _toInt(json['conductor_id'] ?? json['id']),
      nombre: json['nombre']?.toString() ?? json['name']?.toString() ?? 'Conductor',
      ticketsEmitidos: _toInt(json['tickets_emitidos']),
      ticketsRestantes: _toInt(json['tickets_restantes']),
      limiteTickets: _toInt(json['limite_tickets']),
      montoAcumulado: _toDouble(json['monto_acumulado']),
      montoDisponible: _toDouble(json['monto_disponible']),
      limiteMonto: _toDouble(json['limite_monto']),
      puedeVender: json['puede_vender'] == true,
    );
  }
}

class AdminDashboardRepository {
  final Dio _dio = ApiClient.instance.dio;

  /// `GET /api/v1/admin/dashboard` (opcional `?fecha=YYYY-MM-DD`).
  Future<AdminDashboardData> loadDashboard({DateTime? fecha}) async {
    final response = await _dio.get(
      '/admin/dashboard',
      queryParameters: fecha != null
          ? {'fecha': DateFormat('yyyy-MM-dd').format(fecha)}
          : null,
      options: Options(receiveTimeout: const Duration(seconds: 25)),
    );

    final raw = response.data;
    if (raw is! Map) {
      throw FormatException('Respuesta inesperada del servidor (${raw.runtimeType}).');
    }

    final map = Map<String, dynamic>.from(raw);
    // Soporta tanto respuesta directa como envuelta en `{ "data": { ... } }` (JsonResource).
    final payload = (map['resumen_hoy'] == null && map['data'] is Map)
        ? Map<String, dynamic>.from(map['data'] as Map)
        : map;

    return AdminDashboardData.fromJson(payload);
  }

  /// `GET /api/v1/admin/jornadas/activas` — Monitoreo de flota en vivo.
  Future<List<JornadaActivaAdmin>> getJornadasActivas() async {
    final response = await _dio.get('/admin/jornadas/activas');
    final raw = response.data;
    final list = raw is List ? raw : (raw is Map && raw['data'] is List ? raw['data'] as List : const []);
    return list
        .whereType<Map>()
        .map((item) => JornadaActivaAdmin.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  /// `GET /api/v1/admin/conductores/resumen` — Estado del cupo diario por conductor.
  Future<List<ConductorResumenAdmin>> getConductoresResumen() async {
    final response = await _dio.get('/admin/conductores/resumen');
    final raw = response.data;
    final list = raw is List ? raw : (raw is Map && raw['data'] is List ? raw['data'] as List : const []);
    return list
        .whereType<Map>()
        .map((item) => ConductorResumenAdmin.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  /// Extrae el mensaje real de Laravel/HTTP ante un `DioException`, incluyendo
  /// el código HTTP o tipo de error de red para facilitar el diagnóstico.
  static String extractError(
    DioException e, {
    String fallback = 'No se pudo cargar la información.',
  }) {
    final status = e.response?.statusCode;
    final data = e.response?.data;

    String? detail;
    if (data is Map) {
      final err = data['error']?.toString().trim();
      final msg = data['message']?.toString().trim();
      final mensaje = data['mensaje']?.toString().trim();
      if (err != null && err.isNotEmpty) {
        detail = err;
      } else if (data['errors'] is Map) {
        final errors = Map<String, dynamic>.from(data['errors']);
        final joined = errors.values
            .map((v) => v is List ? v.join(', ') : v.toString())
            .where((s) => s.trim().isNotEmpty)
            .join(' · ');
        if (joined.isNotEmpty) detail = joined;
      } else if (msg != null && msg.isNotEmpty) {
        detail = msg;
      } else if (mensaje != null && mensaje.isNotEmpty) {
        detail = mensaje;
      } else if (data['exception'] != null) {
        detail = data['exception'].toString();
      }
    } else if (data is String && data.trim().isNotEmpty) {
      final cleaned = data
          .replaceAll(RegExp(r'<[^>]*>'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (cleaned.isNotEmpty) {
        detail = cleaned.length > 160 ? '${cleaned.substring(0, 160)}…' : cleaned;
      }
    }

    if (detail != null && detail.isNotEmpty) {
      return status != null ? '$detail (HTTP $status)' : detail;
    }

    if (status != null) {
      return '$fallback (HTTP $status)';
    }

    return switch (e.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout =>
        '$fallback (Tiempo de espera agotado)',
      DioExceptionType.connectionError => '$fallback (Sin conexión al servidor)',
      _ => '$fallback (${e.type.name})',
    };
  }
}

Map<String, dynamic> _asMap(dynamic value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return const {};
}

double _toDouble(dynamic value) {
  if (value == null) return 0.0;
  if (value is num) return value.toDouble();
  return num.tryParse(value.toString())?.toDouble() ?? 0.0;
}

double? _toNullableDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return num.tryParse(value.toString())?.toDouble();
}

int _toInt(dynamic value) {
  if (value == null) return 0;
  if (value is num) return value.toInt();
  return num.tryParse(value.toString())?.toInt() ?? 0;
}

int? _toNullableInt(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  return num.tryParse(value.toString())?.toInt();
}

DateTime? _parseDate(dynamic raw) {
  if (raw == null) return null;
  return DateTime.tryParse(raw.toString())?.toLocal();
}
