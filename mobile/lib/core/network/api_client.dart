import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../constants/api_endpoints.dart';
import '../storage/secure_storage_service.dart';
import '../storage/preferences_service.dart';
import 'auth_interceptor.dart';

class ApiClient {
  late final Dio dio;

  ApiClient({
    required SecureStorageService secureStorage,
    required PreferencesService preferencesService,
    VoidCallback? onUnauthorized,
  }) {
    dio = Dio(
      BaseOptions(
        baseUrl: ApiEndpoints.baseUrl,
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 15),
        sendTimeout: const Duration(seconds: 15),
      ),
    );

    dio.interceptors.addAll([
      HostFallbackInterceptor(dio),
      AuthInterceptor(
        secureStorage,
        preferencesService,
        onUnauthorized: onUnauthorized,
      ),
      LogInterceptor(
        // Receipt verification sends the screenshot as base64. Never put that
        // credential-like payload in device logs.
        requestBody: false,
        responseBody: true,
        requestHeader: true,
        responseHeader: false,
        error: true,
      ),
    ]);
  }
}

class HostFallbackInterceptor extends Interceptor {
  final Dio dio;

  HostFallbackInterceptor(this.dio);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.baseUrl = ApiEndpoints.baseUrl;
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    // Only attempt host fallback on connection failure
    if (err.type == DioExceptionType.connectionError ||
        err.type == DioExceptionType.connectionTimeout) {
      final currentHost = ApiEndpoints.activeHost;

      for (final candidate in ApiEndpoints.candidateHosts) {
        if (candidate == currentHost) continue;

        try {
          final testDio = Dio(
            BaseOptions(
              baseUrl: 'http://$candidate/api/v1',
              connectTimeout: const Duration(seconds: 2),
              receiveTimeout: const Duration(seconds: 2),
            ),
          );
          final probe = await testDio.get('/health');
          if (probe.statusCode == 200) {
            // Found working backend host!
            ApiEndpoints.setActiveHost(candidate);
            dio.options.baseUrl = ApiEndpoints.baseUrl;

            final req = err.requestOptions;
            req.baseUrl = ApiEndpoints.baseUrl;

            final response = await dio.fetch(req);
            return handler.resolve(response);
          }
        } catch (_) {
          // Probe next candidate
        }
      }
    }

    handler.next(err);
  }
}
