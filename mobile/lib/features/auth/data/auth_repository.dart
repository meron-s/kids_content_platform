import 'dart:convert';
import 'package:dio/dio.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/storage/secure_storage_service.dart';
import 'models/auth_tokens_model.dart';
import 'models/user_model.dart';

class AuthRepository {
  final ApiClient _apiClient;
  final SecureStorageService _secureStorage;

  AuthRepository(this._apiClient, this._secureStorage);

  Future<({UserModel user, AuthTokensModel tokens})> login({
    required String identifier,
    required String password,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.login,
        data: {
          'identifier': identifier,
          'password': password,
        },
      );

      final data = response.data['data'] as Map<String, dynamic>;
      final user = UserModel.fromJson(data);
      final tokens = AuthTokensModel.fromJson(data['tokens'] as Map<String, dynamic>);

      // Persist auth tokens and cached user profile securely
      await _secureStorage.saveTokens(
        accessToken: tokens.accessToken,
        refreshToken: tokens.refreshToken,
      );
      await _secureStorage.saveUserJson(jsonEncode(user.toJson()));

      return (user: user, tokens: tokens);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<({UserModel user, AuthTokensModel tokens})> registerCreator({
    required String displayName,
    required String email,
    String? phone,
    required String password,
    String? bio,
    String? paymentPref,
    String? paymentAccount,
    String? paymentPhone,
    String? paymentName,
    String? telebirrAccountName,
    String? cbeAccountName,
    String? kycDocumentType,
    String? kycMediaData,
    String? kycContentType,
  }) async {
    try {
      final payload = <String, dynamic>{
        'displayName': displayName,
        'email': email,
        'password': password,
        'country': 'ET',
      };
      if (phone != null && phone.isNotEmpty) payload['phone'] = phone;
      if (bio != null && bio.isNotEmpty) payload['bio'] = bio;
      if (paymentPref != null && paymentPref.isNotEmpty) payload['paymentPref'] = paymentPref;
      if (paymentAccount != null && paymentAccount.isNotEmpty) payload['paymentAccount'] = paymentAccount;
      if (paymentPhone != null && paymentPhone.isNotEmpty) payload['paymentPhone'] = paymentPhone;
      if (paymentName != null && paymentName.isNotEmpty) payload['paymentName'] = paymentName;
      if (telebirrAccountName != null && telebirrAccountName.isNotEmpty) {
        payload['telebirrAccountName'] = telebirrAccountName;
      }
      if (cbeAccountName != null && cbeAccountName.isNotEmpty) {
        payload['cbeAccountName'] = cbeAccountName;
      }
      if (kycDocumentType != null && kycDocumentType.isNotEmpty) {
        payload['kycDocumentType'] = kycDocumentType;
      }
      if (kycMediaData != null && kycMediaData.isNotEmpty) {
        payload['kycMediaData'] = kycMediaData;
      }
      if (kycContentType != null && kycContentType.isNotEmpty) {
        payload['kycContentType'] = kycContentType;
      }

      final response = await _apiClient.dio.post(
        ApiEndpoints.registerCreator,
        data: payload,
      );

      final data = response.data['data'] as Map<String, dynamic>;
      final user = UserModel.fromJson(data);
      final tokens = AuthTokensModel.fromJson(data['tokens'] as Map<String, dynamic>);

      await _secureStorage.saveTokens(
        accessToken: tokens.accessToken,
        refreshToken: tokens.refreshToken,
      );
      await _secureStorage.saveUserJson(jsonEncode(user.toJson()));

      return (user: user, tokens: tokens);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<({UserModel user, AuthTokensModel tokens})> registerParent({
    required String fullName,
    String? email,
    String? phone,
    required String password,
    String? parentPin,
    String preferredLang = 'am',
    String? childNickname,
    String? childAvatarUrl,
    String? childAgeBand,
    int? dailyLimitMin,
  }) async {
    try {
      final payload = <String, dynamic>{
        'fullName': fullName,
        'password': password,
        'parentPin': parentPin ?? password,
        'preferredLang': preferredLang,
      };
      if (email != null && email.trim().isNotEmpty) {
        payload['email'] = email.trim();
      }
      if (phone != null && phone.trim().isNotEmpty) {
        payload['phone'] = phone.trim();
      }
      if (childNickname != null && childNickname.trim().isNotEmpty) {
        payload['childNickname'] = childNickname.trim();
      }
      if (childAvatarUrl != null && childAvatarUrl.trim().isNotEmpty) {
        payload['childAvatarUrl'] = childAvatarUrl.trim();
      }
      if (childAgeBand != null && childAgeBand.trim().isNotEmpty) {
        payload['childAgeBand'] = childAgeBand.trim();
      }
      if (dailyLimitMin != null) {
        payload['dailyLimitMin'] = dailyLimitMin;
      }

      final response = await _apiClient.dio.post(
        ApiEndpoints.registerParent,
        data: payload,
      );

      final data = response.data['data'] as Map<String, dynamic>;
      final user = UserModel.fromJson(data);
      final tokens = AuthTokensModel.fromJson(data['tokens'] as Map<String, dynamic>);

      await _secureStorage.saveTokens(
        accessToken: tokens.accessToken,
        refreshToken: tokens.refreshToken,
      );
      await _secureStorage.saveUserJson(jsonEncode(user.toJson()));

      return (user: user, tokens: tokens);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<UserModel> getMe() async {
    try {
      final response = await _apiClient.dio.get(ApiEndpoints.me);
      final data = response.data['data'] as Map<String, dynamic>;
      final user = UserModel.fromJson(data);
      await _secureStorage.saveUserJson(jsonEncode(user.toJson()));
      return user;
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<bool> verifyParentPin(String pin) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.verifyPin,
        data: {'pin': pin},
      );
      return response.data['success'] == true;
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;
      if (statusCode == 400 || statusCode == 401) {
        final data = e.response?.data;
        if (data is Map &&
            (data['message']?.toString().toLowerCase().contains('pin') ?? false)) {
          return false;
        }
      }
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> logout() async {
    try {
      final refreshToken = await _secureStorage.getRefreshToken();
      if (refreshToken != null) {
        await _apiClient.dio.post(
          ApiEndpoints.logout,
          data: {'refreshToken': refreshToken},
        );
      }
    } catch (_) {
      // Ignore network errors on logout to allow local clearance
    } finally {
      await _secureStorage.clearAuth();
    }
  }
}
