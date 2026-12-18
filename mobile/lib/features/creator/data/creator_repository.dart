import 'dart:io';
import 'package:dio/dio.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exceptions.dart';
import 'models/creator_ledger_model.dart';
import 'models/creator_notification_model.dart';
import 'models/creator_verification_model.dart';
import 'models/creator_video_model.dart';

class CreatorRepository {
  final ApiClient _apiClient;

  CreatorRepository(this._apiClient);

  Future<Map<String, dynamic>> getProfile() async {
    try {
      final response = await _apiClient.dio.get(ApiEndpoints.creatorProfile);
      return response.data['data'] as Map<String, dynamic>;
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<Map<String, dynamic>> updateProfile({
    String? displayName,
    String? bio,
    String? country,
    String? paymentPref,
    String? paymentAccount,
    String? paymentPhone,
    String? paymentName,
    String? telebirrAccountName,
    String? cbeAccountName,
  }) async {
    try {
      final payload = <String, dynamic>{};
      if (displayName != null) payload['displayName'] = displayName;
      if (bio != null) payload['bio'] = bio;
      if (country != null) payload['country'] = country;
      if (paymentPref != null) payload['paymentPref'] = paymentPref;
      if (paymentAccount != null) payload['paymentAccount'] = paymentAccount;
      if (paymentPhone != null) payload['paymentPhone'] = paymentPhone;
      if (paymentName != null) payload['paymentName'] = paymentName;
      if (telebirrAccountName != null) {
        payload['telebirrAccountName'] = telebirrAccountName;
      }
      if (cbeAccountName != null) payload['cbeAccountName'] = cbeAccountName;

      final response = await _apiClient.dio.put(
        ApiEndpoints.creatorProfile,
        data: payload,
      );
      return response.data['data'] as Map<String, dynamic>;
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<String> uploadAvatar(String base64Data) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.creatorAvatar,
        data: {'mediaData': base64Data},
      );
      final data = response.data['data'] as Map<String, dynamic>;
      return data['url'] as String? ?? '';
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<String> uploadBanner(String base64Data) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.creatorBanner,
        data: {'mediaData': base64Data},
      );
      final data = response.data['data'] as Map<String, dynamic>;
      return data['url'] as String? ?? '';
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<Map<String, dynamic>> getPublicChannel(String creatorId) async {
    try {
      final response = await _apiClient.dio.get(ApiEndpoints.creatorChannel(creatorId));
      return response.data['data'] as Map<String, dynamic>;
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<List<CreatorVideoModel>> getVideos({String? status}) async {
    try {
      final response = await _apiClient.dio.get(
        ApiEndpoints.creatorVideos,
        queryParameters: {
          if (status != null && status.isNotEmpty) 'status': status,
        },
      );
      final List list = response.data['data'] as List? ?? [];
      return list
          .map((item) => CreatorVideoModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<Map<String, dynamic>?> getVideoDetails(String videoId) async {
    try {
      final response = await _apiClient.dio.get('${ApiEndpoints.creatorVideos}/$videoId');
      return response.data['data'] as Map<String, dynamic>?;
    } catch (_) {
      return null;
    }
  }

  Future<({String videoId, String uploadUrl, String storageKey})> initiateUpload({
    required String title,
    String? description,
    String? categoryId,
    String? ageBand,
    String? language,
    List<String>? tags,
    String? thumbnailUrl,
    int? durationSec,
    String videoType = 'LONG_FORM',
    String contentType = 'video/mp4',
  }) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.creatorUploadInitiate,
        data: {
          'title': title,
          'videoType': videoType,
          'contentType': contentType,
          if (categoryId != null && categoryId.isNotEmpty)
            'categoryId': categoryId,
          if (durationSec != null && durationSec > 0)
            'durationSec': durationSec,
          if (description != null && description.isNotEmpty)
            'description': description,
          if (ageBand != null && ageBand.isNotEmpty) 'ageBand': ageBand,
          if (language != null && language.isNotEmpty) 'language': language,
          if (tags != null && tags.isNotEmpty) 'tags': tags,
          if (thumbnailUrl != null && thumbnailUrl.isNotEmpty)
            'thumbnailUrl': thumbnailUrl,
        },
      );
      final data = response.data['data'] as Map<String, dynamic>;
      return (
        videoId: data['videoId'] as String? ?? '',
        uploadUrl: data['uploadUrl'] as String? ?? '',
        storageKey: data['storageKey'] as String? ?? '',
      );
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> completeUpload(String videoId) async {
    try {
      await _apiClient.dio.post(
        ApiEndpoints.creatorUploadComplete,
        data: {'videoId': videoId},
      );
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> updateVideoMetadata({
    required String videoId,
    String? title,
    String? description,
    String? ageBand,
    String? language,
    String? thumbnailUrl,
    List<String>? tags,
  }) async {
    try {
      await _apiClient.dio.put(
        ApiEndpoints.creatorVideoById(videoId),
        data: {
          if (title != null && title.isNotEmpty) 'title': title,
          if (description != null && description.isNotEmpty)
            'description': description,
          if (ageBand != null && ageBand.isNotEmpty) 'ageBand': ageBand,
          if (language != null && language.isNotEmpty) 'language': language,
          if (thumbnailUrl != null && thumbnailUrl.isNotEmpty)
            'thumbnailUrl': thumbnailUrl,
          'tags': ?tags,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> submitForReview(String videoId) async {
    try {
      await _apiClient.dio.post(ApiEndpoints.creatorVideoSubmit(videoId));
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> deleteVideo(String videoId) async {
    try {
      await _apiClient.dio.delete(ApiEndpoints.creatorVideoById(videoId));
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  /// Initiates presigned upload URL for a custom thumbnail image
  Future<Map<String, dynamic>> initiateThumbnailUpload({
    String contentType = 'image/jpeg',
  }) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.creatorThumbnailInitiate,
        data: {'contentType': contentType},
      );
      return response.data['data'] as Map<String, dynamic>;
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  /// Uploads binary file directly to S3 / MinIO via the presigned URL
  Future<void> uploadFileToS3({
    required String presignedUrl,
    required File file,
    String contentType = 'video/mp4',
    void Function(int sent, int total)? onProgress,
  }) async {
    try {
      final length = await file.length();
      final stream = file.openRead();
      final rawDio = Dio();

      String targetUrl = presignedUrl;
      final activeIp = ApiEndpoints.activeHost.split(':').first;
      if (activeIp != '127.0.0.1' && activeIp != 'localhost') {
        targetUrl = targetUrl
            .replaceAll('127.0.0.1:9000', '$activeIp:9000')
            .replaceAll('localhost:9000', '$activeIp:9000');
      }

      await rawDio.put(
        targetUrl,
        data: stream,
        options: Options(
          headers: {
            'Content-Type': contentType,
            'Content-Length': length.toString(),
          },
        ),
        onSendProgress: onProgress,
      );
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  /// Uploads binary data directly to S3 / MinIO via the presigned URL
  Future<void> uploadDirectToS3({
    required String presignedUrl,
    required String dummyContent,
    String contentType = 'video/mp4',
    void Function(int sent, int total)? onProgress,
  }) async {
    try {
      // Use clean standalone Dio without backend interceptors to prevent auth header collisions with S3
      final rawDio = Dio();

      String targetUrl = presignedUrl;
      final activeIp = ApiEndpoints.activeHost.split(':').first;
      if (activeIp != '127.0.0.1' && activeIp != 'localhost') {
        targetUrl = targetUrl
            .replaceAll('127.0.0.1:9000', '$activeIp:9000')
            .replaceAll('localhost:9000', '$activeIp:9000');
      }

      await rawDio.put(
        targetUrl,
        data: dummyContent,
        options: Options(
          headers: {
            'Content-Type': contentType,
          },
        ),
        onSendProgress: onProgress,
      );
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<CreatorVerificationStatusModel> getVerificationStatus() async {
    try {
      final response = await _apiClient.dio.get(ApiEndpoints.creatorVerification);
      return CreatorVerificationStatusModel.fromJson(
        response.data['data'] as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<CreatorDocumentModel> uploadVerificationDocument({
    required String documentType,
    required String mediaData,
    String? contentType,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.creatorVerificationDocuments,
        data: {
          'documentType': documentType,
          'mediaData': mediaData,
          'contentType': ?contentType,
        },
      );
      final data = response.data['data'] as Map<String, dynamic>;
      return CreatorDocumentModel.fromJson(
        data['document'] as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> deleteVerificationDocument(String documentId) async {
    try {
      await _apiClient.dio.delete(
        ApiEndpoints.creatorVerificationDocument(documentId),
      );
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<String> submitVerification() async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.creatorVerificationSubmit,
      );
      final data = response.data['data'] as Map<String, dynamic>;
      return data['status'] as String? ?? 'PENDING_REVIEW';
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<CreatorBalanceModel> getBalance() async {
    try {
      final response = await _apiClient.dio.get(ApiEndpoints.creatorLedgerBalance);
      return CreatorBalanceModel.fromJson(
        response.data['data'] as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<List<LedgerEntryModel>> getLedgerHistory({
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final response = await _apiClient.dio.get(
        ApiEndpoints.creatorLedgerHistory,
        queryParameters: {'page': page, 'limit': limit},
      );
      final list = response.data['data']['entries'] as List? ?? [];
      return list
          .map((e) => LedgerEntryModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<List<CreatorWithdrawalModel>> getPayouts() async {
    try {
      final response = await _apiClient.dio.get(ApiEndpoints.creatorPayouts);
      final list = response.data['data'] as List? ?? [];
      return list
          .map((e) => CreatorWithdrawalModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<CreatorWithdrawalModel> requestPayout({
    double amount = 0,
    required String paymentMethod,
    required String paymentAccount,
    String? accountName,
    String? notes,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.creatorPayoutsRequest,
        data: {
          if (amount > 0) 'amount': amount,
          'paymentMethod': paymentMethod,
          'paymentAccount': paymentAccount,
          if (accountName != null && accountName.trim().isNotEmpty)
            'accountName': accountName.trim(),
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        },
      );
      final data = response.data['data']['withdrawal'] as Map<String, dynamic>;
      return CreatorWithdrawalModel.fromJson(data);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<({List<AppNotificationModel> items, int unreadCount})> getNotifications({
    int limit = 30,
  }) async {
    try {
      final response = await _apiClient.dio.get(
        ApiEndpoints.notifications,
        queryParameters: {'limit': limit},
      );
      final data = response.data['data'] as Map<String, dynamic>? ?? {};
      final rawItems = data['items'] as List<dynamic>? ?? [];
      final items = rawItems
          .map((e) => AppNotificationModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final unreadCount = (data['unreadCount'] as num?)?.toInt() ?? 0;
      return (items: items, unreadCount: unreadCount);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> markNotificationRead(String id) async {
    try {
      await _apiClient.dio.post(ApiEndpoints.notificationRead(id));
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  Future<void> markAllNotificationsRead() async {
    try {
      await _apiClient.dio.post(ApiEndpoints.notificationsReadAll);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }
}
