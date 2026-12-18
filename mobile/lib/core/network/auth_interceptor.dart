import 'dart:ui';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../constants/api_endpoints.dart';
import '../storage/secure_storage_service.dart';
import '../storage/preferences_service.dart';

class AuthInterceptor extends Interceptor {
  final SecureStorageService _secureStorage;
  final PreferencesService _prefs;
  final VoidCallback? _onUnauthorized;

  AuthInterceptor(
    this._secureStorage,
    this._prefs, {
    VoidCallback? onUnauthorized,
  }) : _onUnauthorized = onUnauthorized;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // 1. Attach JWT Access Token
    final token = await _secureStorage.getAccessToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }

    // 2. Attach Active Child Profile Context Header (only for child/parent streaming routes)
    final childId = _prefs.activeChildId;
    if (childId != null && childId.isNotEmpty && !options.path.contains('/creator')) {
      options.headers['x-child-profile-id'] = childId;
    }

    final countryCode = PlatformDispatcher.instance.locale.countryCode;
    if (countryCode != null && countryCode.isNotEmpty) {
      options.headers['x-country-code'] = countryCode;
    }

    options.headers['Accept'] = 'application/json';
    options.headers['Content-Type'] = 'application/json';

    return handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final isUnauthorized = err.response?.statusCode == 401;
    final isAuthLoginOrRegister = err.requestOptions.path.contains('/auth/login') ||
        err.requestOptions.path.contains('/auth/register') ||
        err.requestOptions.path.contains('/auth/verify-pin') ||
        err.requestOptions.path.contains('/parent/pin');

    if (isUnauthorized && !isAuthLoginOrRegister) {
      final isRefreshEndpoint = err.requestOptions.path.contains('/auth/refresh');
      if (!isRefreshEndpoint) {
        final refreshToken = await _secureStorage.getRefreshToken();
        if (refreshToken != null && refreshToken.isNotEmpty) {
          try {
            final dio = Dio(BaseOptions(
              baseUrl: err.requestOptions.baseUrl,
              headers: {'Content-Type': 'application/json'},
            ));
            final res = await dio.post(
              ApiEndpoints.refresh,
              data: {'refreshToken': refreshToken},
            );
            if (res.statusCode == 200) {
              final data = res.data['data'] as Map<String, dynamic>;
              final newAccess = data['accessToken'] as String;
              final newRefresh = data['refreshToken'] as String;
              await _secureStorage.saveTokens(
                accessToken: newAccess,
                refreshToken: newRefresh,
              );

              // Retry original request with fresh access token
              final opts = err.requestOptions;
              opts.headers['Authorization'] = 'Bearer $newAccess';
              final response = await dio.fetch(opts);
              return handler.resolve(response);
            }
          } on DioException catch (refreshErr) {
            final refreshStatus = refreshErr.response?.statusCode;
            // If refresh failed due to network/timeout/5xx, preserve stored session
            if (refreshStatus == null || refreshStatus >= 500) {
              return handler.next(err);
            }
          } catch (_) {
            return handler.next(err);
          }
        }
      }

      // 401 unrecoverable (no refresh token or refresh explicitly rejected with 401/403)
      await _secureStorage.clearAuth();
      await _prefs.clearUserSessionData();
      _onUnauthorized?.call();
    }
    return handler.next(err);
  }
}
