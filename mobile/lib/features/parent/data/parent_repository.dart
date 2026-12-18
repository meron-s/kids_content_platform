import 'package:dio/dio.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exceptions.dart';
import 'models/child_profile_model.dart';

class ParentRepository {
  final ApiClient _apiClient;

  ParentRepository(this._apiClient);

  Future<List<ChildProfileModel>> getChildren() async {
    try {
      final response = await _apiClient.dio.get(ApiEndpoints.children);
      final List list = response.data['data'] as List? ?? [];
      return list
          .map((item) => ChildProfileModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<ChildProfileModel> createChild(ChildProfileModel child) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.children,
        data: child.toJson(),
      );
      final data = response.data['data'] as Map<String, dynamic>;
      return ChildProfileModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<ChildProfileModel> updateChild(String id, Map<String, dynamic> updates) async {
    try {
      final response = await _apiClient.dio.put(
        '${ApiEndpoints.children}/$id',
        data: updates,
      );
      final data = response.data['data'] as Map<String, dynamic>;
      return ChildProfileModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> deleteChild(String id, String parentPin) async {
    try {
      await _apiClient.dio.delete(
        '${ApiEndpoints.children}/$id',
        data: {'parentPin': parentPin},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> setPin(String pin) async {
    try {
      await _apiClient.dio.post(
        ApiEndpoints.parentPin,
        data: {'pin': pin},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> changePin(String currentPin, String newPin) async {
    try {
      await _apiClient.dio.put(
        ApiEndpoints.parentPin,
        data: {
          'currentPin': currentPin,
          'newPin': newPin,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<String> uploadAvatar({
    required String avatarData,
    String? contentType,
    String? childId,
  }) async {
    try {
      final payload = <String, dynamic>{'avatarData': avatarData};
      if (contentType != null) payload['contentType'] = contentType;
      if (childId != null) payload['childId'] = childId;

      final response = await _apiClient.dio.post(
        ApiEndpoints.parentAvatar,
        data: payload,
      );
      final data = response.data['data'] as Map<String, dynamic>;
      return data['avatarUrl'] as String? ?? '';
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<Map<String, dynamic>> updateParentProfile({
    String? fullName,
    String? preferredLang,
    String? parentPin,
    String? avatarUrl,
  }) async {
    try {
      final payload = <String, dynamic>{};
      if (fullName != null) payload['fullName'] = fullName;
      if (preferredLang != null) payload['preferredLang'] = preferredLang;
      if (parentPin != null) payload['parentPin'] = parentPin;
      if (avatarUrl != null) payload['avatarUrl'] = avatarUrl;

      final response = await _apiClient.dio.put(
        ApiEndpoints.parentProfile,
        data: payload,
      );
      return response.data['data'] as Map<String, dynamic>;
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<Map<String, dynamic>> getChildControls(String childId) async {
    try {
      final response = await _apiClient.dio.get('${ApiEndpoints.children}/$childId/controls');
      return response.data['data'] as Map<String, dynamic>;
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<Map<String, dynamic>> updateChildControls(
    String childId,
    Map<String, dynamic> controls,
  ) async {
    try {
      final response = await _apiClient.dio.put(
        '${ApiEndpoints.children}/$childId/controls',
        data: controls,
      );
      return response.data['data'] as Map<String, dynamic>;
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<Map<String, dynamic>> grantBonusScreenTime(
    String childId,
    int bonusMin,
  ) async {
    try {
      final response = await _apiClient.dio.post(
        '${ApiEndpoints.children}/$childId/controls/bonus',
        data: {'bonusMin': bonusMin},
      );
      return response.data['data'] as Map<String, dynamic>;
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }
}
