import 'package:dio/dio.dart';
import '../../../core/api/api_client.dart';

class LugaresRepository {
  final Dio _dio = ApiClient.instance.dio;

  Future<List<Map<String, dynamic>>> getLugares() async {
    final response = await _dio.get('/lugares');
    return List<Map<String, dynamic>>.from(response.data);
  }
}