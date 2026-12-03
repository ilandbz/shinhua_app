import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';
import '../../../core/api/api_client.dart';
import 'resumen_conductor.dart';

class TicketsRepository {
  final Dio _dio = ApiClient.instance.dio;
  final _uuid = const Uuid();

  /// Obtiene el resumen del cupo diario del conductor.
  /// GET /api/v1/tickets/resumen-conductor
  Future<ResumenConductor> getResumenConductor() async {
    final response = await _dio.get('/tickets/resumen-conductor');
    return ResumenConductor.fromJson(Map<String, dynamic>.from(response.data));
  }

  /// Vende un pasaje de forma simplificada: origen/destino libres (Lugares),
  /// monto ingresado manualmente, sin viaje ni asiento obligatorios.
  Future<Map<String, dynamic>> sellTicket({
    required int lugarOrigenId,
    required int lugarDestinoId,
    required double precio,
    String? dniPasajero,
    String? nombrePasajero,
    String? telefonoPasajero,
    required String metodoPago, // efectivo|yape|plin|transferencia
    required String tipoDocumento, // BOLETA|FACTURA|TICKET_INTERNO
    int? vehicleId,
    String? placaVehiculo,
    bool idaVuelta = false,
    String? concepto,
    DateTime? emitidoEn,
  }) async {
    final response = await _dio.post('/tickets', data: {
      'uuid_local': _uuid.v4(),
      'lugar_origen_id': lugarOrigenId,
      'lugar_destino_id': lugarDestinoId,
      'precio': precio,
      'dni_pasajero': dniPasajero,
      'nombre_pasajero': nombrePasajero,
      'telefono_pasajero': telefonoPasajero,
      'metodo_pago': metodoPago,
      'tipo_documento': tipoDocumento,
      if (vehicleId != null) 'vehicle_id': vehicleId,
      if (placaVehiculo != null) 'placa_vehiculo': placaVehiculo,
      'ida_vuelta': idaVuelta,
      if (concepto != null && concepto.isNotEmpty) 'concepto': concepto,
      'emitido_en': (emitidoEn ?? DateTime.now()).toUtc().toIso8601String(),
      'emitido_en_contingencia': false,
    });
    return Map<String, dynamic>.from(response.data);
  }

  /// Descarga los bytes del comprobante en PDF de un ticket ya vendido.
  Future<List<int>> downloadPdf(int ticketId) async {
    final response = await _dio.get<List<int>>(
      '/tickets/$ticketId/pdf',
      options: Options(responseType: ResponseType.bytes),
    );
    return response.data!;
  }

  /// Historial de mis propias ventas de pasajes (para admin/conductor).
  Future<List<Map<String, dynamic>>> getMine() async {
    final response = await _dio.get('/tickets', queryParameters: {'mine': '1'});
    return List<Map<String, dynamic>>.from(response.data);
  }

  /// Historial de TODOS los pasajes de la empresa (admin).
  Future<List<Map<String, dynamic>>> getAll() async {
    final response = await _dio.get('/tickets');
    return List<Map<String, dynamic>>.from(response.data);
  }

  /// Anula un ticket con un motivo obligatorio.
  Future<Map<String, dynamic>> anular(int ticketId, String motivo) async {
    final response = await _dio.patch('/tickets/$ticketId/anular', data: {
      'motivo': motivo,
    });
    return Map<String, dynamic>.from(response.data);
  }
}