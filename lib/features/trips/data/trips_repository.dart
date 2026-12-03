import 'dart:convert';
import 'package:dio/dio.dart';
import '../../../core/api/api_client.dart';

class TripsRepository {
  final Dio _dio = ApiClient.instance.dio;
  /// Devuelve TODOS los viajes activos del usuario logueado (abierto o
  /// en_ruta), no solo uno — un mismo usuario (admin/counter) puede
  /// operar varios viajes simultáneos con distintos vehículos.
  Future<List<Map<String, dynamic>>> getMyActiveTrips() async {
    final response = await _dio.get('/trips', queryParameters: {
      'mine': '1',
    });
    final list = List<Map<String, dynamic>>.from(response.data);
    return list.where((t) => t['estado'] == 'abierto' || t['estado'] == 'en_ruta').toList();
  }

  /// Para el admin: TODOS los viajes activos de la empresa, sin filtrar
  /// por conductor asignado (el admin supervisa/opera cualquier viaje).
  Future<List<Map<String, dynamic>>> getAllActiveTrips() async {
    final response = await _dio.get('/trips');
    final list = List<Map<String, dynamic>>.from(response.data);
    return list.where((t) => t['estado'] == 'abierto' || t['estado'] == 'en_ruta').toList();
  }

  /// Devuelve TODOS los viajes propios sin filtrar por estado, más
  /// recientes primero — para la pantalla de historial.
  Future<List<Map<String, dynamic>>> getMyAllTrips() async {
    final response = await _dio.get('/trips', queryParameters: {
      'mine': '1',
    });
    final list = List<Map<String, dynamic>>.from(response.data);
    list.sort((a, b) => (b['fecha_salida'] as String).compareTo(a['fecha_salida'] as String));
    return list;
  }

  /// Para el admin: historial de TODOS los viajes de la empresa, sin
  /// filtrar por conductor asignado.
  Future<List<Map<String, dynamic>>> getAllTrips() async {
    final response = await _dio.get('/trips');
    final list = List<Map<String, dynamic>>.from(response.data);
    list.sort((a, b) => (b['fecha_salida'] as String).compareTo(a['fecha_salida'] as String));
    return list;
  }

  /// Abre un nuevo viaje (manifiesto). Lanza DioException con response.data
  /// disponible si el backend rechaza la validación (422).
  Future<Map<String, dynamic>> openTrip({
    required int routeId,
    required int vehicleId,
    required DateTime fechaSalida,
    String? numeroManifiesto,
    int? conductorId,
  }) async {
    final response = await _dio.post('/trips', data: {
      'route_id': routeId,
      'vehicle_id': vehicleId,
      // El backend espera 'date' (validado con |date). Si el usuario eligió
      // hora, mandamos el datetime completo; si no, solo la fecha (00:00).
      'fecha_salida': fechaSalida.toIso8601String(),
      if (numeroManifiesto != null && numeroManifiesto.isNotEmpty)
        'numero_manifiesto': numeroManifiesto,
      if (conductorId != null) 'conductor_id': conductorId,
    });
    return Map<String, dynamic>.from(response.data);
  }

  /// Consulta el estado de asientos de un viaje: total, ocupados,
  /// disponibles y el layout físico del vehículo (filas/columnas/pasillo).
  Future<Map<String, dynamic>> getSeats(int tripId) async {
    final response = await _dio.get('/trips/$tripId/seats');
    final data = Map<String, dynamic>.from(response.data);

    // Defensa: el layout puede venir como objeto o, por un dato mal
    // guardado en algunos vehículos, como string JSON doblemente
    // codificado. Normalizamos para que la UI siempre reciba un Map.
    final layout = data['layout_asientos'];
    if (layout is String) {
      data['layout_asientos'] = jsonDecode(layout);
    }
    return data;
  }

  /// Cierra un viaje (pasa su estado a 'cerrado'). El backend valida que
  /// seas el dueño del viaje (403 si no).
  Future<void> closeTrip(int tripId) async {
    await _dio.patch('/trips/$tripId/close');
  }
}