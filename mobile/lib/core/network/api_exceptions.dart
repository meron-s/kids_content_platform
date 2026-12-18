import 'dart:convert';
import 'package:dio/dio.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic details;

  ApiException({
    required this.message,
    this.statusCode,
    this.details,
  });

  factory ApiException.fromDioError(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return ApiException(
          message: 'Connection timed out. Please check your internet connection.',
        );
      case DioExceptionType.badResponse:
        final response = error.response;
        final rawData = response?.data;
        final statusCode = response?.statusCode;

        final extracted = _extractErrorMessage(rawData, statusCode);
        final details = _extractDetails(rawData);

        return ApiException(
          message: extracted,
          statusCode: statusCode,
          details: details,
        );
      case DioExceptionType.connectionError:
        return ApiException(
          message: 'Could not connect to the network. Please check your internet connection and retry.',
        );
      case DioExceptionType.cancel:
        return ApiException(message: 'Request was cancelled.');
      default:
        return ApiException(
          message: error.message ?? 'An unexpected network error occurred.',
        );
    }
  }

  static dynamic _extractDetails(dynamic rawData) {
    dynamic data = rawData;
    if (data is String) {
      final trimmed = data.trim();
      if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
        try {
          data = jsonDecode(trimmed);
        } catch (_) {}
      }
    }
    if (data is Map) {
      final errorField = data['error'];
      if (errorField is Map && errorField['details'] != null) {
        return errorField['details'];
      }
      return data['details'] ?? data['errors'] ?? data['data'];
    }
    return null;
  }

  static String _extractErrorMessage(dynamic rawData, int? statusCode) {
    if (rawData == null) {
      if (statusCode != null) {
        return 'Server error (status $statusCode)';
      }
      return 'An error occurred';
    }

    dynamic data = rawData;
    if (data is String) {
      final trimmed = data.trim();
      if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
        try {
          data = jsonDecode(trimmed);
        } catch (_) {
          return trimmed;
        }
      } else if (trimmed.isNotEmpty) {
        // Strip HTML if server returned an HTML error page (e.g. 502/504 Bad Gateway from cloudflare/nginx/vercel)
        if (trimmed.startsWith('<') && trimmed.endsWith('>')) {
          if (statusCode != null) {
            return 'Server error (status $statusCode)';
          }
          return 'Server temporarily unavailable';
        }
        return trimmed;
      }
    }

    if (data is Map) {
      // 1. Check if error.details or details has specific validation messages (e.g. Zod format: [{field: "...", message: "..."}])
      final errorField = data['error'];
      dynamic details = (errorField is Map) ? errorField['details'] : (data['details'] ?? data['errors']);

      if (details is List && details.isNotEmpty) {
        final messages = <String>[];
        for (final item in details) {
          if (item is Map && item['message'] != null) {
            final f = item['field'];
            final m = item['message'].toString().trim();
            if (m.isNotEmpty) {
              messages.add(f != null && f.toString().isNotEmpty ? '$f: $m' : m);
            }
          } else if (item is String && item.trim().isNotEmpty) {
            messages.add(item.trim());
          }
        }
        if (messages.isNotEmpty) {
          return messages.join('\n');
        }
      } else if (details is Map && details.isNotEmpty) {
        final messages = <String>[];
        for (final entry in details.entries) {
          if (entry.value is List) {
            for (final v in (entry.value as List)) {
              if (v != null && v.toString().trim().isNotEmpty) {
                messages.add('${entry.key}: ${v.toString().trim()}');
              }
            }
          } else if (entry.value != null && entry.value.toString().trim().isNotEmpty) {
            messages.add('${entry.key}: ${entry.value.toString().trim()}');
          }
        }
        if (messages.isNotEmpty) {
          return messages.join('\n');
        }
      }

      // 2. Check top-level message (Standard Ethio Kids API format: { success: false, message: "..." })
      if (data['message'] != null) {
        final msg = data['message'];
        if (msg is String && msg.trim().isNotEmpty) {
          return msg.trim();
        } else if (msg is List && msg.isNotEmpty) {
          return msg.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).join('\n');
        }
      }

      // 3. Check error field (can be Map with message, or String)
      if (errorField is Map) {
        if (errorField['message'] != null && errorField['message'].toString().trim().isNotEmpty) {
          return errorField['message'].toString().trim();
        }
      } else if (errorField is String && errorField.trim().isNotEmpty) {
        return errorField.trim();
      }

      // 4. Check errors field
      final errors = data['errors'];
      if (errors is String && errors.trim().isNotEmpty) {
        return errors.trim();
      } else if (errors is List && errors.isNotEmpty) {
        return errors.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).join('\n');
      }

      // 5. Check error_description or description (OAuth2/payment gateways)
      if (data['error_description'] is String && data['error_description'].toString().trim().isNotEmpty) {
        return data['error_description'].toString().trim();
      }
      if (data['description'] is String && data['description'].toString().trim().isNotEmpty) {
        return data['description'].toString().trim();
      }
    }

    if (statusCode != null) {
      return 'Request failed with status $statusCode';
    }
    return 'An error occurred';
  }

  /// Utility helper to extract a clean, user-friendly backend error message from any error object.
  static String extractMessage(dynamic error, {String fallback = 'An error occurred'}) {
    if (error == null) return fallback;
    if (error is ApiException) return error.message;
    if (error is DioException) {
      return ApiException.fromDioError(error).message;
    }
    final str = error.toString().trim();
    if (str.startsWith('Exception: ')) {
      final stripped = str.substring('Exception: '.length).trim();
      return stripped.isNotEmpty ? stripped : fallback;
    }
    return str.isNotEmpty ? str : fallback;
  }

  @override
  String toString() => message;
}
