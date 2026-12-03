import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';
import '../../../core/api/api_client.dart';

class PackagesRepository {
  final Dio _dio = ApiClient.instance.dio;
  final _uuid = const Uuid();

  /// Registra una encomienda simplificada: origen/destino libres (Lugares),
  /// remitente/destinatario identificados por documento (reutilizable),
  /// sin viaje obligatorio.
  Future<Map<String, dynamic>> createPackage({
    required int lugarOrigenId,
    required int lugarDestinoId,
    String? remitenteDocumento,
    String? remitenteNombre,
    String? remitenteTelefono,
    String? destinatarioDocumento,
    String? destinatarioNombre,
    String? destinatarioTelefono,
    required String descripcion,
    double? pesoKg,
    required int cantidadBultos,
    required double precio,
    required String estadoPago, // pagado|por_cobrar
  }) async {
    final response = await _dio.post('/packages', data: {
      'uuid_local': _uuid.v4(),
      'lugar_origen_id': lugarOrigenId,
      'lugar_destino_id': lugarDestinoId,
      'remitente_documento': remitenteDocumento,
      'remitente_nombre': remitenteNombre,
      'remitente_telefono': remitenteTelefono,
      'destinatario_documento': destinatarioDocumento,
      'destinatario_nombre': destinatarioNombre,
      'destinatario_telefono': destinatarioTelefono,
      'descripcion': descripcion,
      'peso_kg': pesoKg,
      'cantidad_bultos': cantidadBultos,
      'precio': precio,
      'estado_pago': estadoPago,
      'emitido_en': DateTime.now().toIso8601String(),
    });
    return Map<String, dynamic>.from(response.data);
  }

  /// Historial de mis propias encomiendas registradas.
  Future<List<Map<String, dynamic>>> getMine() async {
    final response = await _dio.get('/packages', queryParameters: {'mine': '1'});
    return List<Map<String, dynamic>>.from(response.data);
  }

  /// Historial de TODAS las encomiendas de la empresa (admin).
  Future<List<Map<String, dynamic>>> getAll() async {
    final response = await _dio.get('/packages');
    return List<Map<String, dynamic>>.from(response.data);
  }

  Future<Map<String, dynamic>> deliver(int packageId) async {
    final response = await _dio.patch('/packages/$packageId/deliver');
    return Map<String, dynamic>.from(response.data);
  }

  Future<Map<String, dynamic>> anular(int packageId) async {
    final response = await _dio.patch('/packages/$packageId/anular');
    return Map<String, dynamic>.from(response.data);
  }
}