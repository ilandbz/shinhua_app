import 'package:dio/dio.dart';
import '../storage/secure_storage.dart';

/// Cliente HTTP único de la app. Todo Repository debe usar esta instancia,
/// nunca crear un Dio() nuevo en otro lado.
class ApiClient {
  ApiClient._internal() {
    _dio = Dio(
      BaseOptions(
        // TODO: mover a --dart-define o a un archivo de config por entorno
        // (dev / staging / producción) antes de compilar release.
        baseUrl: 'https://transporte.macrocompany.net.pe/api/v1',
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await SecureStorage.instance.readToken();
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          if (error.response?.statusCode == 401) {
            // Token inválido o expirado: limpiar sesión local.
            // La UI (router) debe escuchar este estado y redirigir a Login.
            await SecureStorage.instance.clearToken();
          }
          handler.next(error);
        },
      ),
    );
  }

  static final ApiClient instance = ApiClient._internal();
  late final Dio _dio;

  Dio get dio => _dio;
}
