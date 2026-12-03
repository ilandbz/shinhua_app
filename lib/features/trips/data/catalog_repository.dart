import 'dart:convert';
import 'package:dio/dio.dart';
import '../../../core/api/api_client.dart';

class CatalogRepository {
  final Dio _dio = ApiClient.instance.dio;

  /// Devuelve la lista cruda de rutas tal cual la entrega la API
  /// (id, nombre, tramos[] con tarifas[] anidadas).
  Future<List<Map<String, dynamic>>> getRoutes() async {
    final response = await _dio.get('/routes');
    return List<Map<String, dynamic>>.from(response.data);
  }

  /// Devuelve vehículos activos, ya con layout_asientos decodificado
  /// (la API lo manda como string JSON escapado, no como objeto).
  Future<List<Map<String, dynamic>>> getVehicles({bool onlyActive = true}) async {
    final response = await _dio.get('/vehicles', queryParameters: {
      if (onlyActive) 'activo': '1',
    });
    final list = List<Map<String, dynamic>>.from(response.data);
    for (final v in list) {
      final layout = v['layout_asientos'];
      if (layout is String) {
        v['layout_asientos'] = jsonDecode(layout);
      }
    }
    return list;
  }

  Future<List<Map<String, dynamic>>> getBranches() async {
    final response = await _dio.get('/branches');
    return List<Map<String, dynamic>>.from(response.data);
  }

  /// Solo admin: usuarios con rol conductor/counter, para asignar al abrir un viaje.
  Future<List<Map<String, dynamic>>> getConductores() async {
    final response = await _dio.get('/conductores');
    return List<Map<String, dynamic>>.from(response.data);
  }
}