import 'package:dio/dio.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exceptions.dart';
import 'models/content_product_model.dart';

class ShopRepository {
  final ApiClient _apiClient;

  ShopRepository(this._apiClient);

  Future<List<ContentProductModel>> getProducts({
    String? productType,
    String? search,
  }) async {
    try {
      final queryParams = <String, dynamic>{
        'productType': ?productType,
        'search': ?search,
      };

      final response = await _apiClient.dio.get(
        ApiEndpoints.shopProducts,
        queryParameters: queryParams,
      );
      final list = response.data['data'] as List<dynamic>? ?? [];
      return list
          .map((e) => ContentProductModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<ContentProductModel> getProductById(String id) async {
    try {
      final response = await _apiClient.dio.get(ApiEndpoints.shopProductById(id));
      final data = response.data['data'] as Map<String, dynamic>;
      return ContentProductModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<bool> verifyParentPin(String pin) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.shopVerifyPin,
        data: {'pin': pin},
      );
      final data = response.data['data'] as Map<String, dynamic>?;
      return data?['valid'] as bool? ?? false;
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<Map<String, dynamic>> createCheckout({
    required String productId,
    required String provider, // 'TELEBIRR', 'CBE_BIRR', 'CHAPA'
    String? parentPin,
    String? returnUrl,
  }) async {
    try {
      final payload = <String, dynamic>{
        'productId': productId,
        'provider': provider,
        'parentPin': ?parentPin,
        'returnUrl': ?returnUrl,
      };

      final response = await _apiClient.dio.post(
        ApiEndpoints.shopCheckout,
        data: payload,
      );
      return response.data['data'] as Map<String, dynamic>;
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<List<ContentPurchaseModel>> getPurchases() async {
    try {
      final response = await _apiClient.dio.get(ApiEndpoints.shopPurchases);
      final list = response.data['data'] as List<dynamic>? ?? [];
      return list
          .map((e) => ContentPurchaseModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    } catch (_) {
      return [];
    }
  }
}
