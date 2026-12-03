import 'package:dio/dio.dart';
import '../../../core/api/api_client.dart';

class ConsultaRepository {
  final Dio _dio = ApiClient.instance.dio;

  /// Busca una persona o empresa por documento (DNI de 8 dígitos o RUC de
  /// 11). Devuelve null si no fue encontrado (404 es una respuesta válida,
  /// no un error). Lanza DioException solo ante fallos reales de red/servidor.
  Future<String?> buscarNombrePorDocumento(String documento) async {
    final esRuc = documento.length == 11;
    final endpoint = esRuc ? '/consulta/ruc/$documento' : '/consulta/dni/$documento';
    try {
      final response = await _dio.get(endpoint);
      final datos = response.data['datos'] as Map<String, dynamic>?;
      if (datos == null) return null;

      // Formas posibles según origen:
      // - clientes (ya guardado): {'nombre': '...'} (ya completo)
      // - RENIEC fresco (DNI): {'nombre': 'X', 'apellidos': 'Y'}
      // - SUNAT (RUC): {'razon_social': '...'}
      if (datos['nombre_completo'] != null && (datos['nombre_completo'] as String).trim().isNotEmpty) {
        return (datos['nombre_completo'] as String).trim();
      }
      if (datos['razon_social'] != null) {
        return (datos['razon_social'] as String?)?.trim();
      }
      if (datos['apellidos'] != null) {
        final nombre = (datos['nombre'] as String? ?? '').trim();
        final apellidos = (datos['apellidos'] as String? ?? '').trim();
        return '$nombre $apellidos'.trim();
      }
      return (datos['nombre'] as String?)?.trim();
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  /// Igual que buscarNombrePorDocumento, pero también devuelve el teléfono
  /// si el cliente ya lo tenía guardado (solo aplica cuando origen=clientes;
  /// RENIEC/SUNAT no proveen teléfono).
  Future<Map<String, String?>?> buscarDatosPorDocumento(String documento) async {
    final esRuc = documento.length == 11;
    final endpoint = esRuc ? '/consulta/ruc/$documento' : '/consulta/dni/$documento';
    try {
      final response = await _dio.get(endpoint);
      final datos = response.data['datos'] as Map<String, dynamic>?;
      if (datos == null) return null;

      String? nombre;
      if (datos['nombre_completo'] != null && (datos['nombre_completo'] as String).trim().isNotEmpty) {
        nombre = (datos['nombre_completo'] as String).trim();
      } else if (datos['razon_social'] != null) {
        nombre = (datos['razon_social'] as String?)?.trim();
      } else if (datos['apellidos'] != null) {
        final n = (datos['nombre'] as String? ?? '').trim();
        final a = (datos['apellidos'] as String? ?? '').trim();
        nombre = '$n $a'.trim();
      } else {
        nombre = (datos['nombre'] as String?)?.trim();
      }

      return {
        'nombre': nombre,
        'telefono': (datos['telefono'] as String?)?.trim(),
      };
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }
}