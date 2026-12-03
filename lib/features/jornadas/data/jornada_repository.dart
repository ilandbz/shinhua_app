import 'package:dio/dio.dart';
import '../../../core/api/api_client.dart';

class JornadaRepository {
  final Dio _dio = ApiClient.instance.dio;

  Future<List<Map<String, dynamic>>> getMyJornadas() async {
    final response = await _dio.get('/jornadas', queryParameters: {'mine': '1'});
    return List<Map<String, dynamic>>.from(response.data);
  }

  Future<Map<String, dynamic>> iniciar({required int vehicleId, double? lat, double? lng}) async {
    final response = await _dio.post('/jornadas', data: {
      'vehicle_id': vehicleId,
      if (lat != null) 'lat': lat,
      if (lng != null) 'lng': lng,
    });
    return Map<String, dynamic>.from(response.data);
  }

  Future<void> cerrar(int jornadaId) async {
    await _dio.patch('/jornadas/$jornadaId/cerrar');
  }

  Future<void> sendPosition(int jornadaId, {required double lat, required double lng, double? velocidadKmh}) async {
    await _dio.post('/jornadas/$jornadaId/gps', data: {
      'lat': lat,
      'lng': lng,
      if (velocidadKmh != null) 'velocidad_kmh': velocidadKmh,
    });
  }

  Future<List<Map<String, dynamic>>> getHistory(int jornadaId) async {
    final response = await _dio.get('/jornadas/$jornadaId/gps');
    return List<Map<String, dynamic>>.from(response.data);
  }
}