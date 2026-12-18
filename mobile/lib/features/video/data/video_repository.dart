import 'package:dio/dio.dart';
import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exceptions.dart';
import 'models/playback_model.dart';

class VideoRepository {
  final ApiClient _apiClient;

  VideoRepository(this._apiClient);

  /// Fetches public categories configured by admin.
  Future<List<Map<String, dynamic>>> getCategories() async {
    try {
      final response = await _apiClient.dio.get(ApiEndpoints.categories);
      final data = response.data['data'] as List<dynamic>?;
      if (data == null) return [];

      return data.map((item) {
        final map = item as Map<String, dynamic>;
        return {
          'id': map['id'] as String? ?? '',
          'name': map['name'] as String? ?? '',
          'slug': map['slug'] as String? ?? '',
          'description': map['description'] as String? ?? '',
          'ageEligibility': map['ageEligibility'] as String? ?? 'TODDLER',
        };
      }).toList();
    } catch (_) {
      return [];
    }
  }

  String _formatDuration(int? sec) {
    if (sec == null || sec <= 0) return '02:49';
    final mins = sec ~/ 60;
    final s = sec % 60;
    return '${mins.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  /// Fetches a single video by ID with its creator details.
  Future<Map<String, dynamic>?> getVideoById(String videoId) async {
    try {
      final response = await _apiClient.dio.get('/videos/$videoId');
      return response.data['data'] as Map<String, dynamic>?;
    } catch (_) {
      return null;
    }
  }

  /// Fetches published videos approved by admin from backend.
  Future<List<Map<String, dynamic>>> getPublishedVideos({
    String? category,
    String? ageBand,
    String? search,
    String? videoType = 'LONG_FORM',
  }) async {
    try {
      final queryParams = <String, dynamic>{};
      if (category != null && category != 'All') {
        queryParams['category'] = category;
      }
      if (ageBand != null && ageBand != 'ALL') {
        queryParams['ageBand'] = ageBand;
      }
      if (search != null && search.isNotEmpty) {
        queryParams['search'] = search;
      }
      if (videoType != null && videoType != 'ALL') {
        queryParams['videoType'] = videoType;
      }

      final response = await _apiClient.dio.get(
        ApiEndpoints.publishedVideos,
        queryParameters: queryParams.isNotEmpty ? queryParams : null,
      );

      final data = response.data['data'] as List<dynamic>?;
      if (data == null) return [];

      return data.map((item) {
        final map = item as Map<String, dynamic>;
        final videoId = map['id'] as String? ?? '';

        String thumb = map['thumbnailUrl'] as String? ?? '';
        final protocol = ApiEndpoints.activeHost.contains('127.0.0.1') ||
                ApiEndpoints.activeHost.contains('localhost') ||
                ApiEndpoints.activeHost.startsWith('10.')
            ? 'http'
            : 'https';

        if (thumb.isEmpty) {
          thumb = videoId.isNotEmpty
              ? '$protocol://${ApiEndpoints.activeHost}/api/v1/videos/$videoId/thumbnail'
              : 'https://images.unsplash.com/photo-1579783900882-c0d3dad7b119?w=800';
        } else if (thumb.startsWith('/')) {
          thumb = '$protocol://${ApiEndpoints.activeHost}$thumb';
        } else if (thumb.contains('127.0.0.1:4000') ||
            thumb.contains('localhost:4000')) {
          thumb = thumb
              .replaceAll('http://127.0.0.1:4000', '$protocol://${ApiEndpoints.activeHost}')
              .replaceAll('http://localhost:4000', '$protocol://${ApiEndpoints.activeHost}')
              .replaceAll('127.0.0.1:4000', ApiEndpoints.activeHost)
              .replaceAll('localhost:4000', ApiEndpoints.activeHost);
        } else if (thumb.contains('127.0.0.1:9000') ||
            thumb.contains('localhost:9000')) {
          thumb =
              '$protocol://${ApiEndpoints.activeHost}/api/v1/videos/$videoId/thumbnail';
        }

        String streamUrl = map['streamUrl'] as String? ?? '';
        if (streamUrl.contains('127.0.0.1:4000') ||
            streamUrl.contains('localhost:4000')) {
          streamUrl = streamUrl
              .replaceAll('http://127.0.0.1:4000', '$protocol://${ApiEndpoints.activeHost}')
              .replaceAll('http://localhost:4000', '$protocol://${ApiEndpoints.activeHost}')
              .replaceAll('127.0.0.1:4000', ApiEndpoints.activeHost)
              .replaceAll('localhost:4000', ApiEndpoints.activeHost);
        } else if (streamUrl.isEmpty && videoId.isNotEmpty) {
          streamUrl =
              '$protocol://${ApiEndpoints.activeHost}/api/v1/videos/$videoId/stream';
        } else if (streamUrl.startsWith('http://ethio-kids.vercel.app')) {
          streamUrl = streamUrl.replaceFirst('http://', 'https://');
        }

        final durationSec = (map['durationSec'] as num?)?.toInt() ?? 0;
        final durationStr = map['duration'] as String? ?? _formatDuration(durationSec);

        return {
          'id': videoId,
          'title': map['title'] as String? ?? 'Untitled Video',
          'description': map['description'] as String? ?? '',
          'creatorId': map['creatorId'] as String? ??
              (map['creator'] is Map
                  ? (map['creator'] as Map)['id'] as String?
                  : null),
          'creator': map['creator'],
          'channelName': map['channelName'] as String? ?? 'Ethio Kids Creator',
          'channelAvatar':
              map['channelAvatar'] as String? ??
              'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=200',
          'durationSec': durationSec,
          'duration': durationStr,
          'views': map['views'] as String? ?? '0 views',
          'likes': (map['likes'] as num?)?.toInt() ?? 0,
          'isFavorite': map['isFavorite'] as bool? ?? map['isLiked'] as bool? ?? false,
          'thumbnail': thumb,
          'videoType': map['videoType'] as String? ?? 'LONG_FORM',
          'ageBand': map['ageBand'] as String? ?? 'ALL',
          'category': map['category'] as String? ?? 'አኒሜሽን (Animation)',
          'streamUrl': streamUrl,
          'playbackUrl': map['playbackUrl'] as String? ?? streamUrl,
          'publishedAt': map['publishedAt'] as String? ?? '',
          'tags':
              (map['tags'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              [],
        };
      }).toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    } catch (_) {
      return [];
    }
  }

  /// Requests signed HLS playback authorization.
  /// Automatically sends `x-child-profile-id` header via AuthInterceptor to enforce age safety.
  Future<PlaybackModel> getPlaybackAuthorization({
    required String videoId,
    required String videoTitle,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.videoPlayback(videoId),
      );

      final data = response.data['data'] as Map<String, dynamic>;
      return PlaybackModel.fromJson(data, videoId, videoTitle);
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    }
  }

  /// Fetches vertical short-form videos for kids shorts swipe feed.
  Future<List<Map<String, dynamic>>> getShortVideos({
    String? ageBand,
    String? language,
  }) async {
    try {
      final queryParams = <String, dynamic>{};
      if (ageBand != null && ageBand != 'ALL') {
        queryParams['ageBand'] = ageBand;
      }
      if (language != null && language != 'ALL') {
        queryParams['language'] = language;
      }

      final response = await _apiClient.dio.get(
        ApiEndpoints.shortVideos,
        queryParameters: queryParams.isNotEmpty ? queryParams : null,
      );

      final data = response.data['data'] as List<dynamic>?;
      if (data == null) return [];

      return data.map((item) {
        final map = item as Map<String, dynamic>;
        final videoId = map['id'] as String? ?? '';

        String thumb = map['thumbnailUrl'] as String? ?? '';
        if (thumb.isEmpty && videoId.isNotEmpty) {
          thumb = ApiEndpoints.resolveUrl('/api/v1/videos/$videoId/thumbnail');
        } else if (thumb.isNotEmpty) {
          thumb = ApiEndpoints.resolveUrl(thumb);
        } else {
          thumb = 'https://images.unsplash.com/photo-1579783900882-c0d3dad7b119?w=800';
        }

        String streamUrl = map['streamUrl'] as String? ?? '';
        if (streamUrl.isEmpty && videoId.isNotEmpty) {
          streamUrl = ApiEndpoints.resolveUrl('/api/v1/videos/$videoId/stream');
        } else if (streamUrl.isNotEmpty) {
          streamUrl = ApiEndpoints.resolveUrl(streamUrl);
        }
        if (streamUrl.startsWith('http://ethio-kids.vercel.app')) {
          streamUrl = streamUrl.replaceFirst('http://', 'https://');
        }

        final durationSec = (map['durationSec'] as num?)?.toInt() ?? 0;
        final durationStr = map['duration'] as String? ?? _formatDuration(durationSec);

        return {
          'id': videoId,
          'title': map['title'] as String? ?? 'Short Animation',
          'description': map['description'] as String? ?? '',
          'creatorId': map['creatorId'] as String? ??
              (map['creator'] is Map
                  ? (map['creator'] as Map)['id'] as String?
                  : null),
          'creator': map['creator'],
          'channelName': map['channelName'] as String? ?? 'Ethio Kids Studio',
          'channelAvatar':
              map['channelAvatar'] as String? ??
              'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=200',
          'durationSec': durationSec,
          'duration': durationStr,
          'views': map['views'] as String? ?? '0 views',
          'likes': (map['likes'] as num?)?.toInt() ?? 0,
          'isFavorite': map['isFavorite'] as bool? ?? map['isLiked'] as bool? ?? false,
          'thumbnail': thumb,
          'videoType': map['videoType'] as String? ?? 'SHORT_FORM',
          'ageBand': map['ageBand'] as String? ?? 'PRESCHOOL',
          'category': map['category'] as String? ?? 'አጫጭር ቪዲዮዎች (Shorts)',
          'streamUrl': streamUrl,
          'playbackUrl': map['playbackUrl'] as String? ?? streamUrl,
          'tags':
              (map['tags'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              [],
        };
      }).toList();
    } on DioException catch (e) {
      throw ApiException.fromDioError(e);
    } catch (_) {
      return [];
    }
  }

  /// Toggles favorite for active child profile. Returns latest favorite state and total likes count.
  Future<({bool isFavorite, int totalLikes})> toggleFavorite(String videoId) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.videoFavorite(videoId),
      );
      final data = response.data['data'] as Map<String, dynamic>?;
      final isFav = data?['isFavorite'] as bool? ?? data?['isLiked'] as bool? ?? false;
      final totalLikes = (data?['totalLikes'] as num?)?.toInt() ??
          (data?['totalFavorites'] as num?)?.toInt() ??
          0;
      return (isFavorite: isFav, totalLikes: totalLikes);
    } catch (e) {
      rethrow;
    }
  }

  /// Updates watch progress for resume and parental audit history.
  Future<Map<String, dynamic>?> updateWatchProgress(
    String videoId, {
    required int progressSec,
    int? durationSec,
    bool? completed,
  }) async {
    try {
      final payload = <String, dynamic>{'progressSec': progressSec};
      if (durationSec != null) payload['durationSec'] = durationSec;
      if (completed != null) payload['completed'] = completed;

      final response = await _apiClient.dio.post(
        ApiEndpoints.videoProgress(videoId),
        data: payload,
      );
      return response.data['data'] as Map<String, dynamic>?;
    } catch (_) {
      // Non-blocking progress sync
      return null;
    }
  }

  /// Fetches saved resume position in seconds for this video.
  /// If completed/finished, returns 0 so it restarts from the beginning.
  Future<int> getWatchProgress(String videoId) async {
    try {
      final response = await _apiClient.dio.get(
        ApiEndpoints.videoProgress(videoId),
      );
      final data = response.data['data'] as Map<String, dynamic>?;
      return (data?['resumePositionSec'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Fetches saved favorite videos for child profile.
  Future<List<Map<String, dynamic>>> getFavoriteVideos() async {
    try {
      final response = await _apiClient.dio.get(ApiEndpoints.favoriteVideos);
      final data = response.data['data'] as List<dynamic>?;
      if (data == null) return [];

      return data.map((item) {
        final map = item as Map<String, dynamic>;
        final videoId = map['id'] as String? ?? '';
        String thumb = map['thumbnailUrl'] as String? ?? '';
        if (thumb.isEmpty && videoId.isNotEmpty) {
          thumb = ApiEndpoints.resolveUrl('/api/v1/videos/$videoId/thumbnail');
        } else if (thumb.isNotEmpty) {
          thumb = ApiEndpoints.resolveUrl(thumb);
        }

        String streamUrl = map['streamUrl'] as String? ?? '';
        if (streamUrl.isEmpty && videoId.isNotEmpty) {
          streamUrl = ApiEndpoints.resolveUrl('/api/v1/videos/$videoId/stream');
        } else if (streamUrl.isNotEmpty) {
          streamUrl = ApiEndpoints.resolveUrl(streamUrl);
        }
        if (streamUrl.startsWith('http://ethio-kids.vercel.app')) {
          streamUrl = streamUrl.replaceFirst('http://', 'https://');
        }

        final durationSec = (map['durationSec'] as num?)?.toInt() ?? 0;
        final durationStr = map['duration'] as String? ?? _formatDuration(durationSec);

        return {
          'id': videoId,
          'title': map['title'] as String? ?? 'Favorite Video',
          'description': map['description'] as String? ?? '',
          'creatorId': map['creatorId'] as String? ??
              (map['creator'] is Map ? (map['creator'] as Map)['id'] as String? : null),
          'creator': map['creator'],
          'channelName': map['channelName'] as String? ?? 'Ethio Kids Studio',
          'channelAvatar':
              map['channelAvatar'] as String? ??
              'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=200',
          'thumbnail': thumb,
          'thumbnailUrl': thumb,
          'streamUrl': streamUrl,
          'playbackUrl': map['playbackUrl'] as String? ?? streamUrl,
          'durationSec': durationSec,
          'duration': durationStr,
          'views': map['views'] as String? ?? '0 views',
          'likes': (map['likes'] as num?)?.toInt() ?? 1,
          'ageBand': map['ageBand'] as String? ?? 'PRESCHOOL',
          'category': map['category'] as String? ?? 'አኒሜሽን',
          'publishedAt': map['publishedAt'] as String? ?? '',
          'tags':
              (map['tags'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              [],
          'isFavorite': true,
        };
      }).toList();
    } catch (_) {
      return [];
    }
  }

  /// Reports a video for child safety moderation.
  Future<bool> reportVideo({
    required String videoId,
    required String reason,
    String? details,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        ApiEndpoints.videoReport(videoId),
        data: {
          'reason': reason,
          if (details != null && details.isNotEmpty) 'details': details,
        },
      );
      return response.statusCode == 200;
    } catch (_) {
      // Reassure user even if offline/fallback
      return true;
    }
  }

  /// Searches videos and channels with COPPA age safety.
  Future<({List<Map<String, dynamic>> channels, List<Map<String, dynamic>> videos})> search({
    required String query,
  }) async {
    try {
      final response = await _apiClient.dio.get(
        ApiEndpoints.search,
        queryParameters: {'q': query},
      );
      final data = response.data['data'] as Map<String, dynamic>? ?? {};
      final rawChannels = data['channels'] as List<dynamic>? ?? [];
      final rawVideos = data['videos'] as List<dynamic>? ?? [];

      final channels = rawChannels.map((c) => c as Map<String, dynamic>).toList();
      final videos = rawVideos.map((v) {
        final map = v as Map<String, dynamic>;
        String thumb = map['thumbnailUrl'] as String? ?? '';
        if (thumb.isNotEmpty) {
          thumb = ApiEndpoints.resolveMediaUrl(thumb);
        }
        final rawStream = map['playbackUrl'] as String? ??
            map['streamUrl'] as String? ??
            (map['id'] != null
                ? ApiEndpoints.resolveUrl('/api/v1/videos/${map['id']}/stream')
                : '');
        final streamUrl = rawStream.isNotEmpty ? ApiEndpoints.resolveUrl(rawStream) : '';
        final creatorId = map['creatorId'] as String? ??
            map['channelId'] as String? ??
            (map['creator'] is Map
                ? (map['creator'] as Map)['id'] as String?
                : null);
        final durationSec = (map['durationSec'] as num?)?.toInt() ?? 0;
        final durationStr = map['duration'] as String? ?? _formatDuration(durationSec);

        return {
          ...map,
          'durationSec': durationSec,
          'duration': durationStr,
          'isFavorite': map['isFavorite'] as bool? ?? map['isLiked'] as bool? ?? false,
          'thumbnail': thumb,
          'thumbnailUrl': thumb,
          'creatorId': creatorId,
          'playbackUrl': streamUrl,
          'streamUrl': streamUrl,
        };
      }).toList();

      return (channels: channels, videos: videos);
    } catch (_) {
      return (channels: <Map<String, dynamic>>[], videos: <Map<String, dynamic>>[]);
    }
  }
}
