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
    String tipoDocumento = 'TICKET_INTERNO', // TICKET_INTERNO|BOLETA|FACTURA
    DateTime? emitidoEn,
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
      'tipo_documento': tipoDocumento,
      'emitido_en': (emitidoEn ?? DateTime.now()).toUtc().toIso8601String(),
    });
    return Map<String, dynamic>.from(response.data);
  }

  /// Descarga los bytes del comprobante en PDF de una encomienda registrada.
  Future<List<int>> downloadPdf(int packageId) async {
    final response = await _dio.get<List<int>>(
      '/packages/$packageId/pdf',
      options: Options(responseType: ResponseType.bytes),
    );
    return response.data!;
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
    if (response.data is Map) {
      return Map<String, dynamic>.from(response.data as Map);
    }
    return const {'ok': true};
  }

  Future<Map<String, dynamic>> anular(int packageId, {String? motivo}) async {
    final trimmed = motivo?.trim();
    final response = await _dio.patch(
      '/packages/$packageId/anular',
      data: (trimmed != null && trimmed.isNotEmpty) ? {'motivo': trimmed} : null,
    );
    if (response.data is Map) {
      return Map<String, dynamic>.from(response.data as Map);
    }
    return const {'ok': true};
  }

  /// Extrae el mensaje real devuelto por Laravel (`error`, `errors`, `message`).
  static String extractError(
    DioException e, {
    String fallback = 'No se pudo completar la operación.',
  }) {
    final status = e.response?.statusCode;
    final data = e.response?.data;

    if (data is Map) {
      final err = data['error']?.toString().trim();
      if (err != null && err.isNotEmpty) return err;

      if (data['errors'] is Map) {
        final errors = Map<String, dynamic>.from(data['errors'] as Map);
        final lines = <String>[];
        for (final value in errors.values) {
          if (value is List) {
            final joined = value
                .map((v) => v.toString().trim())
                .where((s) => s.isNotEmpty)
                .join(', ');
            if (joined.isNotEmpty) lines.add(joined);
          } else {
            final s = value.toString().trim();
            if (s.isNotEmpty) lines.add(s);
          }
        }
        if (lines.isNotEmpty) return lines.join('\n');
      }

      final msg = data['message']?.toString().trim();
      if (msg != null && msg.isNotEmpty) return msg;
    }

    if (status == 403) {
      return 'No tienes permiso para realizar esta acción.';
    }
    if (status == 401) {
      return 'Tu sesión ha expirado. Vuelve a iniciar sesión.';
    }
    if (status != null) {
      return '$fallback (HTTP $status)';
    }

    return switch (e.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout =>
        'Tiempo de espera agotado. Intenta nuevamente.',
      DioExceptionType.connectionError =>
        'Sin conexión con el servidor. Verifica tu internet.',
      _ => fallback,
    };
  }
}