import 'package:dio/dio.dart';
import '../../../core/api/api_client.dart';

class RoutesManagementRepository {
  final Dio _dio = ApiClient.instance.dio;

  Future<List<Map<String, dynamic>>> getRoutes() async {
    final response = await _dio.get('/admin/routes');
    return List<Map<String, dynamic>>.from(response.data);
  }

  Future<Map<String, dynamic>> createRoute({
    required String nombre,
    required String origen,
    required String destino,
    required String ubigeoOrigen,
    required String ubigeoDestino,
  }) async {
    final response = await _dio.post('/admin/routes', data: {
      'nombre': nombre,
      'origen': origen,
      'destino': destino,
      'ubigeo_origen': ubigeoOrigen,
      'ubigeo_destino': ubigeoDestino,
    });
    return Map<String, dynamic>.from(response.data);
  }

  Future<void> toggleActivo(int routeId) async {
    await _dio.patch('/admin/routes/$routeId/toggle');
  }

  Future<Map<String, dynamic>> addTariff({
    required int routeId,
    required String origenTramo,
    required String destinoTramo,
    required String ubigeoOrigen,
    required String ubigeoDestino,
    required double precio,
    required String clase, // normal|vip
  }) async {
    final response = await _dio.post('/admin/routes/$routeId/tariffs', data: {
      'origen_tramo': origenTramo,
      'destino_tramo': destinoTramo,
      'ubigeo_origen': ubigeoOrigen,
      'ubigeo_destino': ubigeoDestino,
      'precio': precio,
      'clase': clase,
    });
    return Map<String, dynamic>.from(response.data);
  }

  Future<void> deleteTariff(int tariffId) async {
    await _dio.delete('/admin/routes/tariffs/$tariffId');
  }
}