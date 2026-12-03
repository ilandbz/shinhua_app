import 'package:dio/dio.dart';
import '../../../core/api/api_client.dart';

class LugaresManagementRepository {
  final Dio _dio = ApiClient.instance.dio;

  Future<List<Map<String, dynamic>>> getAll() async {
    final response = await _dio.get('/admin/lugares');
    return List<Map<String, dynamic>>.from(response.data);
  }

  Future<Map<String, dynamic>> create(String nombre) async {
    final response = await _dio.post('/admin/lugares', data: {'nombre': nombre});
    return Map<String, dynamic>.from(response.data);
  }

  Future<void> toggle(int lugarId) async {
    await _dio.patch('/admin/lugares/$lugarId/toggle');
  }
}