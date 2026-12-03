import 'package:dio/dio.dart';
import '../../../core/api/api_client.dart';

class UbigeoRepository {
  final Dio _dio = ApiClient.instance.dio;

  Future<List<Map<String, dynamic>>> getDepartamentos() async {
    final response = await _dio.get('/ubigeo/departamentos');
    return List<Map<String, dynamic>>.from(response.data);
  }

  Future<List<Map<String, dynamic>>> getProvincias(int departamentoId) async {
    final response = await _dio.get('/ubigeo/departamentos/$departamentoId/provincias');
    return List<Map<String, dynamic>>.from(response.data);
  }

  Future<List<Map<String, dynamic>>> getDistritos(int provinciaId) async {
    final response = await _dio.get('/ubigeo/provincias/$provinciaId/distritos');
    return List<Map<String, dynamic>>.from(response.data);
  }
}