import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../data/models/creator_ledger_model.dart';
import '../../data/models/creator_notification_model.dart';
import '../../data/models/creator_verification_model.dart';
import '../../data/models/creator_video_model.dart';

class CreatorState {
  final List<CreatorVideoModel> videos;
  final Map<String, dynamic>? profile;
  final CreatorVerificationStatusModel? verificationStatus;
  final CreatorBalanceModel? balance;
  final List<CreatorWithdrawalModel> payouts;
  final List<LedgerEntryModel> ledgerEntries;
  final List<AppNotificationModel> notifications;
  final int unreadNotificationsCount;
  final bool isLoading;
  final String? errorMessage;
  final double uploadProgress;
  final bool isUploading;

  const CreatorState({
    this.videos = const [],
    this.profile,
    this.verificationStatus,
    this.balance,
    this.payouts = const [],
    this.ledgerEntries = const [],
    this.notifications = const [],
    this.unreadNotificationsCount = 0,
    this.isLoading = false,
    this.errorMessage,
    this.uploadProgress = 0.0,
    this.isUploading = false,
  });

  // Creators are verified by default unless explicitly rejected or suspended
  bool get isVerified =>
      verificationStatus?.status != 'REJECTED' &&
      verificationStatus?.status != 'SUSPENDED';

  CreatorState copyWith({
    List<CreatorVideoModel>? videos,
    Map<String, dynamic>? profile,
    CreatorVerificationStatusModel? verificationStatus,
    CreatorBalanceModel? balance,
    List<CreatorWithdrawalModel>? payouts,
    List<LedgerEntryModel>? ledgerEntries,
    List<AppNotificationModel>? notifications,
    int? unreadNotificationsCount,
    bool? isLoading,
    String? errorMessage,
    double? uploadProgress,
    bool? isUploading,
  }) {
    return CreatorState(
      videos: videos ?? this.videos,
      profile: profile ?? this.profile,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      balance: balance ?? this.balance,
      payouts: payouts ?? this.payouts,
      ledgerEntries: ledgerEntries ?? this.ledgerEntries,
      notifications: notifications ?? this.notifications,
      unreadNotificationsCount:
          unreadNotificationsCount ?? this.unreadNotificationsCount,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      uploadProgress: uploadProgress ?? this.uploadProgress,
      isUploading: isUploading ?? this.isUploading,
    );
  }
}

class CreatorNotifier extends StateNotifier<CreatorState> {
  final Ref _ref;

  CreatorNotifier(this._ref) : super(const CreatorState()) {
    loadCreatorData();
  }

  void reset() {
    state = const CreatorState();
  }

  Future<void> loadCreatorData() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final repo = _ref.read(creatorRepositoryProvider);
      final profileFuture = repo.getProfile();
      final videosFuture = repo.getVideos();
      final verificationFuture = repo
          .getVerificationStatus()
          .then<CreatorVerificationStatusModel?>((v) => v)
          .catchError((_) => state.verificationStatus);
      final balanceFuture = repo
          .getBalance()
          .then<CreatorBalanceModel?>((b) => b)
          .catchError((_) => state.balance);
      final payoutsFuture = repo
          .getPayouts()
          .catchError((_) => state.payouts);
      final notifFuture = repo
          .getNotifications()
          .then<({List<AppNotificationModel> items, int unreadCount})?>((n) => n)
          .catchError((_) => null);

      final profile = await profileFuture;
      final videos = await videosFuture;
      final verification = await verificationFuture;
      final balance = await balanceFuture;
      final payouts = await payoutsFuture;
      final notifRes = await notifFuture;

      state = state.copyWith(
        isLoading: false,
        profile: profile,
        videos: videos,
        verificationStatus: verification,
        balance: balance,
        payouts: payouts,
        notifications: notifRes?.items ?? state.notifications,
        unreadNotificationsCount:
            notifRes?.unreadCount ?? state.unreadNotificationsCount,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: ApiException.extractMessage(e));
    }
  }

  Future<bool> uploadAndPublishVideo({
    required String title,
    required String description,
    required String ageBand,
    required String language,
    required String videoType,
    File? videoFile,
    File? thumbnailFile,
    String? customThumbnailUrl,
    List<String> tags = const [],
    String? categoryId,
    int? durationSec,
  }) async {
    state = state.copyWith(
      isUploading: true,
      uploadProgress: 0.05,
      errorMessage: null,
    );

    try {
      final repo = _ref.read(creatorRepositoryProvider);
      String? resolvedThumbnailUrl =
          (customThumbnailUrl != null && customThumbnailUrl.trim().isNotEmpty)
              ? customThumbnailUrl.trim()
              : null;

      // 1. If real thumbnail file is selected, upload it directly to S3
      if (thumbnailFile != null && await thumbnailFile.exists()) {
        state = state.copyWith(uploadProgress: 0.15);
        try {
          final ext = thumbnailFile.path.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg';
          final thumbInit = await repo.initiateThumbnailUpload(contentType: ext);
          final thumbUploadUrl = thumbInit['uploadUrl'] as String;
          await repo.uploadFileToS3(
            presignedUrl: thumbUploadUrl,
            file: thumbnailFile,
            contentType: ext,
          );
          resolvedThumbnailUrl = thumbInit['publicUrl'] as String?;
        } catch (e) {
          // If thumbnail upload fails, fallback to custom or placeholder
        }
      }

      // 2. Initiate presigned upload in backend with full metadata
      state = state.copyWith(uploadProgress: 0.25);
      final uploadInit = await repo.initiateUpload(
        title: title,
        description: description,
        categoryId: categoryId,
        ageBand: ageBand,
        language: language,
        tags: tags,
        thumbnailUrl: resolvedThumbnailUrl,
        videoType: videoType,
        durationSec: durationSec,
        contentType: 'video/mp4',
      );

      // 3. Direct upload of real video binary to S3 / MinIO via presigned PUT URL
      state = state.copyWith(uploadProgress: 0.40);
      if (videoFile != null && await videoFile.exists()) {
        await repo.uploadFileToS3(
          presignedUrl: uploadInit.uploadUrl,
          file: videoFile,
          contentType: 'video/mp4',
          onProgress: (sent, total) {
            if (total > 0) {
              final ratio = (sent / total).clamp(0.0, 1.0);
              state = state.copyWith(uploadProgress: 0.40 + ratio * 0.40);
            }
          },
        );
      } else {
        throw Exception('A valid video file is required for upload.');
      }

      // 4. Mark upload as complete (backend verifies object in S3)
      state = state.copyWith(uploadProgress: 0.85);
      try {
        await repo.completeUpload(uploadInit.videoId);
      } catch (_) {}

      // 5. Update full metadata (thumbnailUrl, tags, description, ageBand, language)
      state = state.copyWith(uploadProgress: 0.92);
      await repo.updateVideoMetadata(
        videoId: uploadInit.videoId,
        title: title,
        description: description,
        ageBand: ageBand,
        language: language,
        thumbnailUrl: resolvedThumbnailUrl,
        tags: tags,
      );

      // 6. Submit for Admin Moderation
      state = state.copyWith(uploadProgress: 1.0);
      try {
        await repo.submitForReview(uploadInit.videoId);
      } catch (_) {}

      // Refresh videos list
      await loadCreatorData();
      state = state.copyWith(isUploading: false, uploadProgress: 0.0);
      return true;
    } catch (e) {
      state = state.copyWith(
        isUploading: false,
        uploadProgress: 0.0,
        errorMessage: ApiException.extractMessage(e),
      );
      return false;
    }
  }

  Future<bool> deleteVideo(String videoId) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final repo = _ref.read(creatorRepositoryProvider);
      await repo.deleteVideo(videoId);
      await loadCreatorData();
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: ApiException.extractMessage(e));
      return false;
    }
  }

  Future<bool> updateProfile({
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
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final repo = _ref.read(creatorRepositoryProvider);
      await repo.updateProfile(
        displayName: displayName,
        bio: bio,
        country: country,
        paymentPref: paymentPref,
        paymentAccount: paymentAccount,
        paymentPhone: paymentPhone,
        paymentName: paymentName,
        telebirrAccountName: telebirrAccountName,
        cbeAccountName: cbeAccountName,
      );
      final refreshed = await repo.getProfile();
      state = state.copyWith(isLoading: false, profile: refreshed);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: ApiException.extractMessage(e));
      return false;
    }
  }

  Future<bool> uploadAvatar(String base64Data) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final repo = _ref.read(creatorRepositoryProvider);
      final newUrl = await repo.uploadAvatar(base64Data);
      final updatedProfile = Map<String, dynamic>.from(state.profile ?? {});
      updatedProfile['avatarUrl'] = newUrl;
      state = state.copyWith(isLoading: false, profile: updatedProfile);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: ApiException.extractMessage(e));
      return false;
    }
  }

  Future<bool> uploadBanner(String base64Data) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final repo = _ref.read(creatorRepositoryProvider);
      final newUrl = await repo.uploadBanner(base64Data);
      final updatedProfile = Map<String, dynamic>.from(state.profile ?? {});
      updatedProfile['bannerUrl'] = newUrl;
      state = state.copyWith(isLoading: false, profile: updatedProfile);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: ApiException.extractMessage(e));
      return false;
    }
  }

  Future<void> refreshVerificationStatus() async {
    try {
      final repo = _ref.read(creatorRepositoryProvider);
      final status = await repo.getVerificationStatus();
      state = state.copyWith(verificationStatus: status);
    } catch (_) {}
  }

  Future<bool> uploadVerificationDocument({
    required String documentType,
    required String mediaData,
    String? contentType,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final repo = _ref.read(creatorRepositoryProvider);
      await repo.uploadVerificationDocument(
        documentType: documentType,
        mediaData: mediaData,
        contentType: contentType,
      );
      await refreshVerificationStatus();
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: ApiException.extractMessage(e));
      return false;
    }
  }

  Future<bool> deleteVerificationDocument(String documentId) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final repo = _ref.read(creatorRepositoryProvider);
      await repo.deleteVerificationDocument(documentId);
      await refreshVerificationStatus();
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: ApiException.extractMessage(e));
      return false;
    }
  }

  Future<bool> submitVerification() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final repo = _ref.read(creatorRepositoryProvider);
      await repo.submitVerification();
      await refreshVerificationStatus();
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: ApiException.extractMessage(e));
      return false;
    }
  }

  Future<void> refreshBalance() async {
    try {
      final repo = _ref.read(creatorRepositoryProvider);
      final balance = await repo.getBalance();
      state = state.copyWith(balance: balance);
    } catch (_) {}
  }

  Future<void> refreshPayouts() async {
    try {
      final repo = _ref.read(creatorRepositoryProvider);
      final payouts = await repo.getPayouts();
      state = state.copyWith(payouts: payouts);
    } catch (_) {}
  }

  Future<void> loadLedgerHistory({int page = 1, int limit = 20}) async {
    try {
      final repo = _ref.read(creatorRepositoryProvider);
      final entries = await repo.getLedgerHistory(page: page, limit: limit);
      state = state.copyWith(ledgerEntries: entries);
    } catch (_) {}
  }

  Future<bool> requestPayout({
    double amount = 0,
    required String paymentMethod,
    required String paymentAccount,
    String? accountName,
    String? notes,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final repo = _ref.read(creatorRepositoryProvider);
      await repo.requestPayout(
        amount: amount,
        paymentMethod: paymentMethod,
        paymentAccount: paymentAccount,
        accountName: accountName,
        notes: notes,
      );
      await Future.wait([
        refreshBalance(),
        refreshPayouts(),
        refreshNotifications(),
      ]);
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: ApiException.extractMessage(e));
      return false;
    }
  }

  Future<void> refreshNotifications() async {
    try {
      final repo = _ref.read(creatorRepositoryProvider);
      final res = await repo.getNotifications();
      state = state.copyWith(
        notifications: res.items,
        unreadNotificationsCount: res.unreadCount,
      );
    } catch (_) {}
  }

  Future<void> markNotificationRead(String id) async {
    try {
      final updated = state.notifications
          .map((n) => n.id == id ? n.copyWith(isRead: true) : n)
          .toList();
      final unread = updated.where((n) => !n.isRead).length;
      state = state.copyWith(
        notifications: updated,
        unreadNotificationsCount: unread,
      );
      final repo = _ref.read(creatorRepositoryProvider);
      await repo.markNotificationRead(id);
    } catch (_) {}
  }

  Future<void> markAllNotificationsRead() async {
    try {
      final updated = state.notifications
          .map((n) => n.copyWith(isRead: true))
          .toList();
      state = state.copyWith(
        notifications: updated,
        unreadNotificationsCount: 0,
      );
      final repo = _ref.read(creatorRepositoryProvider);
      await repo.markAllNotificationsRead();
    } catch (_) {}
  }
}

final creatorProvider =
    StateNotifierProvider<CreatorNotifier, CreatorState>((ref) {
  return CreatorNotifier(ref);
});
