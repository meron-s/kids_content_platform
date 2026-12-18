import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/age_band_badge.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../creator/presentation/providers/creator_provider.dart';
import '../../../parent/presentation/providers/parent_provider.dart';

class VideoPlayerScreen extends ConsumerStatefulWidget {
  final String? videoId;
  final String playbackUrl;
  final String title;
  final String? description;
  final String? publishedAt;
  final String? views;
  final int? likes;
  final bool? isFavorite;
  final String? channelName;
  final String? channelAvatar;
  final String? ageBand;
  final List<String>? tags;
  final bool isCreator;
  final String? status;
  final String? videoType;
  final String? language;
  final int? durationSeconds;
  final String? createdAt;
  final String? creatorId;

  const VideoPlayerScreen({
    super.key,
    this.videoId,
    this.creatorId,
    required this.playbackUrl,
    required this.title,
    this.description,
    this.publishedAt,
    this.views,
    this.likes,
    this.isFavorite,
    this.channelName,
    this.channelAvatar,
    this.ageBand,
    this.tags,
    this.isCreator = false,
    this.status,
    this.videoType,
    this.language,
    this.durationSeconds,
    this.createdAt,
  });

  @override
  ConsumerState<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends ConsumerState<VideoPlayerScreen>
    with WidgetsBindingObserver {
  VideoPlayerController? _videoPlayerController;
  ChewieController? _chewieController;
  bool _isLoading = true;
  bool _isClosing = false;
  bool _isOpeningNext = false;
  bool _hasSyncedFinalProgress = false;
  String? _errorMessage;
  bool _isLiked = false;
  int _likeCount = 0;
  bool _isLikeToggling = false;
  bool _isDescriptionExpanded = false;

  // Volume Control
  double _volume = 1.0;
  bool _isMuted = false;
  bool _showVolumeSlider = false;

  List<Map<String, dynamic>> _recommendedVideos = [];
  Timer? _watchProgressTimer;
  int _lastSyncedPos = -1;

  // Resolved Creator info for navigation & profile display
  String? _effectiveCreatorId;
  String? _effectiveChannelName;
  String? _effectiveChannelAvatar;
  bool _effectiveCreatorVerified = false;

  // Creator Video Analytics State
  Map<String, dynamic>? _creatorVideoStats;
  bool _isLoadingCreatorStats = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _isLiked = widget.isFavorite ?? false;
    _likeCount = widget.likes ?? 0;
    _effectiveCreatorId = widget.creatorId;
    _effectiveChannelName = widget.channelName;
    _effectiveChannelAvatar = widget.channelAvatar;
    _initializePlayer();
    if (!widget.isCreator) {
      _fetchUpNextVideos();
      _syncLiveVideoDetails();
    } else {
      _fetchCreatorVideoStats();
    }
  }

  Future<void> _syncLiveVideoDetails() async {
    if (widget.videoId == null || widget.videoId!.isEmpty) return;
    try {
      final videoRepo = ref.read(videoRepositoryProvider);
      final details = await videoRepo.getVideoById(widget.videoId!);
      if (details != null && mounted) {
        setState(() {
          _effectiveCreatorId =
              details['creatorId'] as String? ??
              (details['creator'] is Map
                  ? (details['creator'] as Map)['id'] as String?
                  : null) ??
              _effectiveCreatorId;
          final liveChannelName = details['channelName'] as String? ??
              (details['creator'] is Map
                  ? (details['creator'] as Map)['displayName'] as String?
                  : null);
          if (liveChannelName != null && liveChannelName.isNotEmpty) {
            if (_effectiveChannelName == null ||
                _effectiveChannelName == 'Ethio Kids Creator' ||
                _effectiveChannelName == 'Ethio Kids Studio') {
              _effectiveChannelName = liveChannelName;
            }
          }
          final liveAvatar = details['channelAvatar'] as String? ??
              (details['creator'] is Map
                  ? (details['creator'] as Map)['avatarUrl'] as String?
                  : null);
          if (liveAvatar != null && liveAvatar.isNotEmpty) {
            _effectiveChannelAvatar ??= liveAvatar;
          }
          final creatorMap = details['creator'] as Map?;
          _effectiveCreatorVerified =
              details['channelVerified'] == true ||
              creatorMap?['isVerified'] == true ||
              creatorMap?['status'] == 'APPROVED';
          if (details['isFavorite'] != null || details['isLiked'] != null) {
            _isLiked =
                details['isFavorite'] as bool? ??
                details['isLiked'] as bool? ??
                _isLiked;
          }
          if (details['likes'] != null || details['likesCount'] != null) {
            _likeCount =
                (details['likes'] as num?)?.toInt() ??
                (details['likesCount'] as num?)?.toInt() ??
                _likeCount;
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _fetchCreatorVideoStats() async {
    if (widget.videoId == null) return;
    setState(() => _isLoadingCreatorStats = true);
    try {
      final details = await ref
          .read(creatorRepositoryProvider)
          .getVideoDetails(widget.videoId!);
      if (details != null && mounted) {
        setState(() {
          _creatorVideoStats = details;
          if (details['likesCount'] != null) {
            _likeCount = (details['likesCount'] as num).toInt();
          }
        });
      }
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => _isLoadingCreatorStats = false);
      }
    }
  }

  void _stopPlayer() {
    try {
      final controller = _videoPlayerController;
      if (controller != null && controller.value.isInitialized) {
        controller.setVolume(0.0);
        controller.pause();
      }
      _chewieController?.pause();
    } catch (_) {}
  }

  void _openCreatorChannel() {
    final cid = _effectiveCreatorId ?? widget.creatorId;
    if (cid == null || cid.isEmpty) return;
    _stopPlayer();
    context.push('/creator-channel/$cid');
  }

  Future<void> _handleBack() async {
    if (_isClosing) return;
    _watchProgressTimer?.cancel();
    if (!_hasSyncedFinalProgress) {
      _hasSyncedFinalProgress = true;
      _syncWatchProgress(force: true);
    }
    _stopPlayer();

    if (mounted) {
      setState(() => _isClosing = true);
    }

    try {
      if (_chewieController?.isFullScreen == true) {
        _chewieController?.exitFullScreen();
      }
    } catch (_) {}

    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _stopPlayer();
    }
  }

  bool _isAgeEligible(String childAgeBand, String videoAgeBand) {
    const ranks = {
      'TODDLER': 1,
      'PRESCHOOL': 2,
      'SCHOOL_AGE': 3,
      'PRE_TEEN': 4,
    };
    if (videoAgeBand == 'ALL' || videoAgeBand.isEmpty) return true;
    final childRank = ranks[childAgeBand.toUpperCase()] ?? 2;
    final videoRank = ranks[videoAgeBand.toUpperCase()] ?? 2;
    return childRank >= videoRank;
  }

  Future<void> _fetchUpNextVideos() async {
    try {
      final activeChild = ref.read(parentProvider).activeChild;
      final list = await ref
          .read(videoRepositoryProvider)
          .getPublishedVideos(
            ageBand: activeChild?.ageBand,
            videoType: 'LONG_FORM',
          );
      if (mounted) {
        setState(() {
          _recommendedVideos = list
              .where((v) {
                if (v['id'] == widget.videoId) return false;
                if ((v['videoType'] as String? ?? 'LONG_FORM') == 'SHORT_FORM') {
                  return false;
                }
                if (activeChild != null) {
                  final videoAgeBand = (v['ageBand'] as String? ?? 'ALL')
                      .toUpperCase();
                  if (!_isAgeEligible(activeChild.ageBand, videoAgeBand)) {
                    return false;
                  }
                }
                return true;
              })
              .take(6)
              .toList();
        });
      }
    } catch (_) {}
  }

  void _setupChewieController() {
    final controller = _videoPlayerController;
    if (controller == null) return;
    _chewieController?.dispose();
    _chewieController = ChewieController(
      videoPlayerController: controller,
      autoPlay: true,
      looping: false,
      aspectRatio: controller.value.aspectRatio > 0
          ? controller.value.aspectRatio
          : 16 / 9,
      allowFullScreen: true,
      deviceOrientationsOnEnterFullScreen: [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ],
      deviceOrientationsAfterFullScreen: [
        DeviceOrientation.portraitUp,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ],
      materialProgressColors: ChewieProgressColors(
        playedColor: AppColors.primary,
        handleColor: AppColors.primaryDark,
        backgroundColor: Colors.white24,
        bufferedColor: Colors.white54,
      ),
      placeholder: Container(
        color: Colors.black,
        child: const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      ),
    );
  }

  Future<void> _initializePlayer() async {
    try {
      String authorizedPlaybackUrl = '';
      // 1. If in Kids Mode, verify Playback Authorization against Parental Controls (Bedtime & Daily Limit)
      if (widget.videoId != null && !widget.isCreator) {
        try {
          final authRes = await ref
              .read(videoRepositoryProvider)
              .getPlaybackAuthorization(
                videoId: widget.videoId!,
                videoTitle: widget.title,
              );
          if (authRes.playbackUrl.isNotEmpty) {
            authorizedPlaybackUrl = authRes.playbackUrl;
          }
        } on ApiException catch (e) {
          if (e.statusCode == 403 && e.details is Map) {
            final details = e.details as Map;
            final reason = details['reason'] as String?;
            if (reason == 'BEDTIME_LOCKOUT' ||
                reason == 'DAILY_LIMIT_EXCEEDED') {
              if (mounted) {
                context.go(
                  '/child-lockout',
                  extra: {
                    'reason': reason,
                    'nickname': details['nickname'],
                    'dailyLimitMin': details['dailyLimitMin'],
                    'watchedMin': details['watchedMin'],
                    'bedtimeStart': details['bedtimeStart'],
                    'bedtimeEnd': details['bedtimeEnd'],
                  },
                );
                return;
              }
            } else if (reason == 'SUBSCRIPTION_REQUIRED') {
              // Payment integration is deferred; allow playback via direct stream URL
            }
          }
        } catch (_) {}
      }

      final protocol =
          ApiEndpoints.activeHost.contains('127.0.0.1') ||
              ApiEndpoints.activeHost.contains('localhost') ||
              ApiEndpoints.activeHost.startsWith('10.')
          ? 'http'
          : 'https';

      String url = authorizedPlaybackUrl.isNotEmpty
          ? authorizedPlaybackUrl
          : (widget.playbackUrl.isNotEmpty
                ? widget.playbackUrl
                : (widget.videoId != null && widget.videoId!.isNotEmpty
                      ? '$protocol://${ApiEndpoints.activeHost}/api/v1/videos/${widget.videoId}/stream'
                      : ''));

      if (url.isEmpty) {
        throw Exception('No video stream URL or video ID provided');
      }

      url = url
          .replaceAll(
            'http://127.0.0.1:4000',
            '$protocol://${ApiEndpoints.activeHost}',
          )
          .replaceAll(
            'http://localhost:4000',
            '$protocol://${ApiEndpoints.activeHost}',
          )
          .replaceAll('127.0.0.1:4000', ApiEndpoints.activeHost)
          .replaceAll('localhost:4000', ApiEndpoints.activeHost)
          .replaceAll('127.0.0.1:9000', ApiEndpoints.activeHost)
          .replaceAll('localhost:9000', ApiEndpoints.activeHost);

      if (url.startsWith('http://ethio-kids.vercel.app')) {
        url = url.replaceFirst('http://', 'https://');
      }

      // Pre-resolve HTTP 302 redirects so player doesn't fail on cross-protocol redirects
      if (url.startsWith('http://') && url.contains('/stream')) {
        try {
          final client = HttpClient();
          client.connectionTimeout = const Duration(seconds: 3);
          final request = await client.getUrl(Uri.parse(url));
          request.followRedirects = false;
          final response = await request.close();
          if (response.isRedirect) {
            final location = response.headers.value(HttpHeaders.locationHeader);
            if (location != null && location.isNotEmpty) {
              url = location;
            }
          }
        } catch (_) {}
      }

      final controller = VideoPlayerController.networkUrl(Uri.parse(url));
      _videoPlayerController = controller;

      await controller.initialize();
      if (_isClosing || !mounted) {
        controller.dispose();
        _videoPlayerController = null;
        return;
      }
      controller.setVolume(_volume);

      // YouTube-style Resume: Check if there is previous watch progress
      int resumeSec = 0;
      if (widget.videoId != null) {
        try {
          resumeSec = await ref
              .read(videoRepositoryProvider)
              .getWatchProgress(widget.videoId!);
        } catch (_) {}
      }

      if (_isClosing || !mounted) return;

      if (resumeSec > 0 &&
          controller.value.duration.inSeconds > resumeSec) {
        await controller.seekTo(Duration(seconds: resumeSec));
      }

      _setupChewieController();
      _startWatchProgressTimer();

      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = null;
        });

        if (resumeSec > 0 && context.mounted) {
          final resumeMins = resumeSec ~/ 60;
          final resumeRemSec = resumeSec % 60;
          final timeStr =
              '${resumeMins.toString().padLeft(2, '0')}:${resumeRemSec.toString().padLeft(2, '0')}';
          final tr = ref.read(appStringsProvider);
          AppToast.showInfo(
            context,
            tr.get('resumed_from_time', {'time': timeStr}),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = ApiException.extractMessage(e);
        });
      }
    }
  }

  void _toggleRotateFullScreen() {
    if (_chewieController != null) {
      if (_chewieController!.isFullScreen) {
        _chewieController!.exitFullScreen();
      } else {
        _chewieController!.enterFullScreen();
      }
    }
  }

  void _toggleMute() {
    setState(() {
      _isMuted = !_isMuted;
    });
    _videoPlayerController?.setVolume(_isMuted ? 0.0 : _volume);
  }

  void _changeVolume(double newVol) {
    setState(() {
      _volume = newVol;
      _isMuted = newVol == 0.0;
    });
    _videoPlayerController?.setVolume(newVol);
  }

  String _formatPostedTime(String? dateStr) {
    final tr = ref.read(appStringsProvider);
    if (dateStr == null || dateStr.isEmpty) return tr.get('recently_posted');
    try {
      final date = DateTime.parse(dateStr);
      final diff = DateTime.now().difference(date);
      if (diff.inDays == 0) {
        if (diff.inHours == 0) {
          final mins = diff.inMinutes.clamp(1, 59);
          return tr.get('mins_ago', {'count': '$mins'});
        }
        return tr.get('hours_ago_long', {'count': '${diff.inHours}'});
      } else if (diff.inDays < 7) {
        return tr.get('days_ago_long', {'count': '${diff.inDays}'});
      } else if (diff.inDays < 30) {
        final weeks = (diff.inDays / 7).floor();
        return tr.get('weeks_ago_long', {'count': '$weeks'});
      } else {
        return '${date.day}/${date.month}/${date.year}';
      }
    } catch (_) {
      return tr.get('recently_posted');
    }
  }

  void _startWatchProgressTimer() {
    _watchProgressTimer?.cancel();
    _watchProgressTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      _syncWatchProgress();
    });
  }

  void _syncWatchProgress({bool force = false}) {
    final controller = _videoPlayerController;
    if (widget.videoId == null ||
        controller == null ||
        !controller.value.isInitialized) {
      return;
    }
    final isPlaying = controller.value.isPlaying;
    if (!isPlaying && !force) return;

    final pos = controller.value.position.inSeconds;
    final dur = controller.value.duration.inSeconds;
    if (pos > 0 && (pos != _lastSyncedPos || force)) {
      _lastSyncedPos = pos;
      ref
          .read(videoRepositoryProvider)
          .updateWatchProgress(
            widget.videoId!,
            progressSec: pos,
            durationSec: dur,
            completed: dur > 0 && pos >= dur * 0.9,
          )
          .then((res) {
            if (res != null && res['limitExceeded'] == true && mounted) {
              _stopPlayer();
              context.go(
                '/child-lockout',
                extra: {
                  'reason': 'DAILY_LIMIT_EXCEEDED',
                  'dailyLimitMin': res['dailyLimitMin'],
                  'watchedMin': (res['watchedSecToday'] as num?) != null
                      ? (res['watchedSecToday'] as num).toInt() ~/ 60
                      : null,
                },
              );
            }
          });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _watchProgressTimer?.cancel();
    if (!_hasSyncedFinalProgress) {
      _hasSyncedFinalProgress = true;
      _syncWatchProgress(force: true);
    }
    _stopPlayer();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _chewieController?.dispose();
    _videoPlayerController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final authUser = ref.watch(authProvider).user;
    final isCreator = widget.isCreator || authUser?.role == 'CREATOR';
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    return PopScope(
      canPop: _isClosing,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBack();
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: SafeArea(
          child: Column(
            children: [
              // Top 16:9 Video Player with Custom Interactive Header Controls
              Stack(
                children: [
                  AspectRatio(
                    aspectRatio: isLandscape
                        ? (MediaQuery.of(context).size.width /
                              (MediaQuery.of(context).size.height - 20))
                        : (16 / 9),
                    child: Container(
                      color: Colors.black,
                      child: _isClosing
                          ? const SizedBox.expand()
                          : _isLoading
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: AppColors.primary,
                              ),
                            )
                          : _errorMessage != null
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Text(
                                  _errorMessage!,
                                  style: const TextStyle(color: Colors.white70),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            )
                          : _chewieController != null
                          ? Chewie(controller: _chewieController!)
                          : const SizedBox.shrink(),
                    ),
                  ),

                  // Floating Top Left Back Button
                  Positioned(
                    top: 10,
                    left: 12,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: Colors.white,
                        ),
                        onPressed: _handleBack,
                        tooltip: tr.get('back'),
                      ),
                    ),
                  ),

                  // Floating Top Right Action Pill (Volume + Rotate Fullscreen)
                  Positioned(
                    top: 10,
                    right: 12,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Interactive Volume Slider Popout
                        if (_showVolumeSlider)
                          Container(
                            height: 38,
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${(_isMuted ? 0 : (_volume * 100)).round()}%',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                SizedBox(
                                  width: 90,
                                  child: SliderTheme(
                                    data: SliderTheme.of(context).copyWith(
                                      trackHeight: 3,
                                      thumbShape: const RoundSliderThumbShape(
                                        enabledThumbRadius: 6,
                                      ),
                                      activeTrackColor: AppColors.primary,
                                      inactiveTrackColor: Colors.white24,
                                      thumbColor: Colors.white,
                                    ),
                                    child: Slider(
                                      value: _isMuted ? 0 : _volume,
                                      min: 0.0,
                                      max: 1.0,
                                      onChanged: _changeVolume,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                        // Volume Icon Button (Tap = toggle mute)
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            icon: Icon(
                              _isMuted || _volume == 0
                                  ? Icons.volume_off_rounded
                                  : (_volume < 0.5
                                        ? Icons.volume_down_rounded
                                        : Icons.volume_up_rounded),
                              color: Colors.white,
                              size: 20,
                            ),
                            onPressed: _toggleMute,
                            tooltip: _isMuted ? 'Unmute' : 'Mute',
                          ),
                        ),
                        const SizedBox(width: 4),
                        // Volume slider popout toggle button
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            icon: Icon(
                              _showVolumeSlider
                                  ? Icons.tune
                                  : Icons.linear_scale_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                            onPressed: () {
                              setState(() {
                                _showVolumeSlider = !_showVolumeSlider;
                              });
                            },
                            tooltip: tr.get('adjust_volume'),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Rotate / Full Screen Button
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            icon: const Icon(
                              Icons.fullscreen_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                            onPressed: _toggleRotateFullScreen,
                            tooltip: tr.get('full_screen'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              // Video Details and Recommended Feed (Scrollable, only in portrait)
              if (!isLandscape)
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Video Metadata Card
                        Container(
                          padding: const EdgeInsets.all(16),
                          color: theme.cardColor,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // 1. Video Title
                              Text(
                                widget.title,
                                style: GoogleFonts.outfit(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: theme.colorScheme.onSurface,
                                  height: 1.3,
                                ),
                              ),
                              const SizedBox(height: 8),

                              // 2. Views and When it was posted row
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.remove_red_eye_outlined,
                                        size: 14,
                                        color: theme.colorScheme.onSurface
                                            .withValues(alpha: 0.6),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        widget.views ?? '0 views',
                                        style: GoogleFonts.outfit(
                                          fontSize: 12,
                                          color: theme.colorScheme.onSurface
                                              .withValues(alpha: 0.6),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    '•',
                                    style: TextStyle(
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.4),
                                    ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.access_time_rounded,
                                        size: 14,
                                        color: theme.colorScheme.onSurface
                                            .withValues(alpha: 0.6),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        _formatPostedTime(widget.publishedAt),
                                        style: GoogleFonts.outfit(
                                          fontSize: 12,
                                          color: theme.colorScheme.onSurface
                                              .withValues(alpha: 0.6),
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),

                              // 3. Creator Channel Row & Like Action
                              Row(
                                children: [
                                  GestureDetector(
                                    onTap: _openCreatorChannel,
                                    child: ClipOval(
                                      child: Container(
                                        width: 40,
                                        height: 40,
                                        color: AppColors.primaryLight,
                                        child: Image.network(
                                          (_effectiveChannelAvatar != null &&
                                                  _effectiveChannelAvatar!
                                                      .isNotEmpty)
                                              ? ApiEndpoints.resolveMediaUrl(
                                                  _effectiveChannelAvatar!,
                                                )
                                              : (widget.channelAvatar != null &&
                                                    widget
                                                        .channelAvatar!
                                                        .isNotEmpty)
                                              ? ApiEndpoints.resolveMediaUrl(
                                                  widget.channelAvatar!,
                                                )
                                              : 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=200',
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) => Center(
                                            child: Text(
                                              (_effectiveChannelName ??
                                                      widget.channelName ??
                                                      'E')[0]
                                                  .toUpperCase(),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.primaryDark,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: _openCreatorChannel,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  _effectiveChannelName ??
                                                      widget.channelName ??
                                                      'Ethio Tales Animation Studio',
                                                  style: GoogleFonts.outfit(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w700,
                                                    color: theme
                                                        .colorScheme
                                                        .onSurface,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                              if (_effectiveCreatorVerified ||
                                                  (widget.isCreator &&
                                                      ref
                                                          .watch(creatorProvider)
                                                          .isVerified)) ...[
                                                const SizedBox(width: 4),
                                                const Icon(
                                                  Icons.verified,
                                                  size: 14,
                                                  color: AppColors.primaryDark,
                                                ),
                                              ],
                                            ],
                                          ),
                                          Text(
                                            (_effectiveCreatorVerified ||
                                                    (widget.isCreator &&
                                                        ref
                                                            .watch(
                                                                creatorProvider)
                                                            .isVerified))
                                                ? tr.get('verified_creator')
                                                : tr.get('channel'),
                                            style: GoogleFonts.outfit(
                                              fontSize: 11,
                                              color: theme.colorScheme.onSurface
                                                  .withValues(alpha: 0.6),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  // Like Button & Creator Read-Only Badge
                                  if (isCreator)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? const Color(0xFF1E1E1E)
                                            : AppColors.surfaceSubtle,
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(
                                          color: isDark
                                              ? Colors.white12
                                              : AppColors.border,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.favorite_rounded,
                                            size: 16,
                                            color: Colors.redAccent,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            tr.get('likes_count_label', {'count': '$_likeCount'}),
                                            style: GoogleFonts.outfit(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color:
                                                  theme.colorScheme.onSurface,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  else ...[
                                    GestureDetector(
                                      onTap: _isLikeToggling
                                          ? null
                                          : () async {
                                              if (widget.videoId == null) {
                                                return;
                                              }
                                              setState(
                                                () => _isLikeToggling = true,
                                              );
                                              try {
                                                final res = await ref
                                                    .read(
                                                      videoRepositoryProvider,
                                                    )
                                                    .toggleFavorite(
                                                      widget.videoId!,
                                                    );
                                                if (mounted) {
                                                  setState(() {
                                                    _isLiked = res.isFavorite;
                                                    _likeCount = res.totalLikes;
                                                  });
                                                }
                                              } catch (e) {
                                                if (context.mounted) {
                                                  AppToast.showError(
                                                    context,
                                                    ApiException.extractMessage(e),
                                                  );
                                                }
                                              } finally {
                                                if (mounted) {
                                                  setState(
                                                    () =>
                                                        _isLikeToggling = false,
                                                  );
                                                }
                                              }
                                            },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 7,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _isLiked
                                              ? AppColors.primaryLight
                                              : (isDark
                                                    ? const Color(0xFF1E1E1E)
                                                    : AppColors.surfaceSubtle),
                                          borderRadius: BorderRadius.circular(
                                            18,
                                          ),
                                          border: Border.all(
                                            color: _isLiked
                                                ? AppColors.primary
                                                : (isDark
                                                      ? Colors.white12
                                                      : AppColors.border),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              _isLiked
                                                  ? Icons.favorite_rounded
                                                  : Icons
                                                        .favorite_border_rounded,
                                              size: 16,
                                              color: _isLiked
                                                  ? Colors.redAccent
                                                  : theme.colorScheme.onSurface,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              '$_likeCount',
                                              style: GoogleFonts.outfit(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                color: _isLiked
                                                    ? Colors.redAccent
                                                    : theme
                                                          .colorScheme
                                                          .onSurface,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    // Report Button
                                    GestureDetector(
                                      onTap: () => _showReportSheet(context),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 7,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? const Color(0xFF1E1E1E)
                                              : AppColors.surfaceSubtle,
                                          borderRadius: BorderRadius.circular(
                                            18,
                                          ),
                                          border: Border.all(
                                            color: isDark
                                                ? Colors.white12
                                                : AppColors.border,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.flag_outlined,
                                              size: 15,
                                              color: theme.colorScheme.onSurface
                                                  .withValues(alpha: 0.6),
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              tr.get('report'),
                                              style: GoogleFonts.outfit(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: theme
                                                    .colorScheme
                                                    .onSurface
                                                    .withValues(alpha: 0.7),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 14),

                              // 4. Video Description Card
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF1E1E1E)
                                      : AppColors.surfaceSubtle,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isDark
                                        ? Colors.white12
                                        : AppColors.border.withValues(
                                            alpha: 0.6,
                                          ),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.notes_rounded,
                                          size: 15,
                                          color: AppColors.primaryDark,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          tr.get('about_this_story'),
                                          style: GoogleFonts.outfit(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                            color: theme.colorScheme.onSurface,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      (widget.description != null &&
                                              widget.description!.isNotEmpty)
                                          ? widget.description!
                                          : tr.get('default_video_description'),
                                      maxLines: _isDescriptionExpanded
                                          ? null
                                          : 3,
                                      overflow: _isDescriptionExpanded
                                          ? TextOverflow.visible
                                          : TextOverflow.ellipsis,
                                      style: GoogleFonts.outfit(
                                        fontSize: 13,
                                        color: theme.colorScheme.onSurface
                                            .withValues(alpha: 0.8),
                                        height: 1.4,
                                      ),
                                    ),
                                    if ((widget.description?.length ?? 0) > 80)
                                      GestureDetector(
                                        onTap: () {
                                          setState(() {
                                            _isDescriptionExpanded =
                                                !_isDescriptionExpanded;
                                          });
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                            top: 6,
                                          ),
                                          child: Text(
                                            _isDescriptionExpanded
                                                ? tr.get('show_less')
                                                : tr.get('show_more'),
                                            style: GoogleFonts.outfit(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
                                              color: isDark
                                                  ? AppColors.primary
                                                  : AppColors.primaryDark,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),

                              // 5. Age Classification and Tags Row
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  AgeBandBadge(
                                    ageBand: widget.ageBand ?? 'PRESCHOOL',
                                  ),
                                  if (widget.tags != null &&
                                      widget.tags!.isNotEmpty)
                                    ...widget.tags!.map(
                                      (t) => _PillTag(label: t),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Up Next Section (for viewers) or Video Performance Section (for creators)
                        if (isCreator)
                          _buildCreatorVideoStatsSection()
                        else if (_recommendedVideos.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 6,
                            ),
                            child: Text(
                              tr.get('up_next'),
                              style: GoogleFonts.outfit(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                          ),

                          // Up Next Video Feed
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 6,
                            ),
                            itemCount: _recommendedVideos.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final item = _recommendedVideos[index];
                              return GestureDetector(
                                onTap: () {
                                  if (_isOpeningNext || _isClosing) return;
                                  _isOpeningNext = true;
                                  _stopPlayer();
                                  context.pushReplacement(
                                    '/video-player',
                                    extra: {
                                      'id': item['id'],
                                      'videoId': item['id'],
                                      'creatorId': item['creatorId'] ??
                                          (item['creator'] is Map
                                              ? (item['creator'] as Map)['id']
                                              : null) ??
                                          item['channelId'],
                                      'playbackUrl':
                                          item['playbackUrl'] ??
                                          item['streamUrl'] ??
                                          '',
                                      'title': item['title'] as String? ?? 'Video',
                                      'description':
                                          item['description'] as String? ?? '',
                                      'views': item['views'] as String? ?? '0 views',
                                      'publishedAt':
                                          item['publishedAt'] as String? ?? '',
                                      'channelName':
                                          item['channelName'] ??
                                          item['channel'] ??
                                          'Ethio Kids',
                                      'channelAvatar': item['channelAvatar'],
                                      'ageBand':
                                          item['ageBand'] as String? ?? 'PRESCHOOL',
                                      'likes': (item['likes'] as num?)?.toInt(),
                                      'isFavorite': item['isFavorite'] as bool?,
                                      'durationSeconds':
                                          (item['durationSec'] as num?)?.toInt(),
                                      'durationSec':
                                          (item['durationSec'] as num?)?.toInt(),
                                    },
                                  );
                                },
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: theme.cardColor,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isDark
                                          ? Colors.white12
                                          : AppColors.border,
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Row(
                                    children: [
                                      // Thumbnail
                                      SizedBox(
                                        width: 130,
                                        height: 80,
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            Image.network(
                                              (item['thumbnail'] ?? '')
                                                  as String,
                                              fit: BoxFit.cover,
                                              errorBuilder:
                                                  (
                                                    context,
                                                    error,
                                                    stackTrace,
                                                  ) => Container(
                                                    color:
                                                        AppColors.primaryLight,
                                                    child: const Icon(
                                                      Icons.movie_outlined,
                                                      color:
                                                          AppColors.primaryDark,
                                                    ),
                                                  ),
                                            ),
                                            Positioned(
                                              bottom: 6,
                                              right: 6,
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 5,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.75),
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  (item['duration'] ?? '00:00')
                                                      as String,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 9,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      // Metadata
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8,
                                            horizontal: 4,
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item['title'] as String,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: GoogleFonts.outfit(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                  color: theme
                                                      .colorScheme
                                                      .onSurface,
                                                  height: 1.2,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                '${item['channelName'] ?? item['channel'] ?? 'Ethio Kids'} • ${item['views'] ?? '0 views'}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              AgeBandBadge(
                                                ageBand:
                                                    (item['ageBand'] ??
                                                            'PRESCHOOL')
                                                        as String,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showReportSheet(BuildContext context) {
    final tr = ref.read(appStringsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final reasons = [
      tr.get('report_reason_inappropriate'),
      tr.get('report_reason_scary'),
      tr.get('report_reason_quality'),
      tr.get('report_reason_wrong_age'),
      tr.get('report_reason_other'),
    ];

    String selectedReason = reasons.first;
    final textController = TextEditingController();
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            top: 20,
            left: 20,
            right: 20,
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.flag_rounded,
                          color: Colors.redAccent,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tr.get('report_video_title'),
                              style: GoogleFonts.outfit(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                            Text(
                              tr.get('inappropriate_content_safety'),
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: 0.6,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          color: theme.colorScheme.onSurface,
                        ),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    tr.get('why_reporting_video'),
                    style: GoogleFonts.outfit(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...reasons.map((r) {
                    final isSelected = selectedReason == r;
                    return GestureDetector(
                      onTap: () => setSheetState(() => selectedReason = r),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primaryLight
                              : (isDark
                                    ? const Color(0xFF222222)
                                    : AppColors.surfaceSubtle),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : (isDark ? Colors.white12 : AppColors.border),
                            width: 1.2,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isSelected
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_off_rounded,
                              size: 18,
                              color: isSelected
                                  ? AppColors.primaryDark
                                  : theme.colorScheme.onSurface.withValues(
                                      alpha: 0.5,
                                    ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                r,
                                style: GoogleFonts.outfit(
                                  fontSize: 12.5,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isSelected && !isDark
                                      ? AppColors.textPrimary
                                      : theme.colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 10),
                  TextField(
                    controller: textController,
                    maxLines: 2,
                    style: GoogleFonts.outfit(
                      fontSize: 13,
                      color: theme.colorScheme.onSurface,
                    ),
                    decoration: InputDecoration(
                      hintText: tr.get('additional_details_optional'),
                      hintStyle: GoogleFonts.outfit(
                        fontSize: 12,
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.45,
                        ),
                      ),
                      filled: true,
                      fillColor: isDark
                          ? const Color(0xFF222222)
                          : AppColors.surfaceSubtle,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: isDark ? Colors.white12 : AppColors.border,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: isDark ? Colors.white12 : AppColors.border,
                        ),
                      ),
                      contentPadding: const EdgeInsets.all(12),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            setSheetState(() => isSubmitting = true);
                            if (widget.videoId != null) {
                              await ref
                                  .read(videoRepositoryProvider)
                                  .reportVideo(
                                    videoId: widget.videoId!,
                                    reason: selectedReason,
                                    details: textController.text.trim(),
                                  );
                            }
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (context.mounted) {
                              AppToast.showSuccess(
                                context,
                                tr.get('report_submitted_thanks'),
                              );
                            }
                          },
                    child: isSubmitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            tr.get('submit_report'),
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _formatDuration(int? totalSeconds) {
    if (totalSeconds == null || totalSeconds <= 0) return '0:00';
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  Color _getStatusColor(String? status) {
    switch (status?.toUpperCase()) {
      case 'PUBLISHED':
        return Colors.green;
      case 'IN_REVIEW':
        return Colors.amber.shade800;
      case 'PROCESSING':
        return Colors.blue;
      case 'DRAFT':
      default:
        return Colors.grey.shade700;
    }
  }

  Widget _buildCreatorVideoStatsSection() {
    if (_isLoadingCreatorStats && _creatorVideoStats == null) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }
    final tr = ref.watch(appStringsProvider);
    final status =
        _creatorVideoStats?['status'] as String? ??
        widget.status ??
        'PUBLISHED';
    final views =
        _creatorVideoStats?['viewsCount']?.toString() ?? widget.views ?? '0';
    final watchHours =
        (_creatorVideoStats?['totalWatchHours'] as num?)?.toStringAsFixed(1) ??
        ((widget.durationSeconds ?? 0) > 0
            ? ((widget.durationSeconds! / 3600)).toStringAsFixed(1)
            : '0.0');
    final watchMins =
        (_creatorVideoStats?['totalWatchMinutes'] as num?)?.toInt() ?? 0;
    final videoType =
        _creatorVideoStats?['videoType'] as String? ??
        widget.videoType ??
        'LONG_FORM';
    final language =
        _creatorVideoStats?['language'] as String? ??
        widget.language ??
        tr.get('amharic');
    final ageBand =
        _creatorVideoStats?['ageBand'] as String? ??
        widget.ageBand ??
        'PRESCHOOL';
    final durationSec =
        (_creatorVideoStats?['durationSeconds'] as num?)?.toInt() ??
        widget.durationSeconds ??
        0;
    final createdAt =
        _creatorVideoStats?['createdAt'] as String? ??
        widget.createdAt ??
        widget.publishedAt;

    final statusColor = _getStatusColor(status);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.insights_rounded,
                      size: 18,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    tr.get('video_performance'),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      status.toUpperCase(),
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 4 Metric KPI Cards
          Row(
            children: [
              Expanded(
                child: _buildMetricCard(
                  icon: Icons.remove_red_eye_rounded,
                  iconColor: const Color(0xFF2563EB),
                  label: tr.get('views_label_bilingual'),
                  value: views,
                  subtext: tr.get('audience_reaches'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMetricCard(
                  icon: Icons.timer_outlined,
                  iconColor: const Color(0xFFD97706),
                  label: tr.get('watch_time'),
                  value: tr.get('watch_hours_short', {'hours': watchHours}),
                  subtext: tr.get('watch_mins_total', {'mins': '$watchMins'}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildMetricCard(
            icon: Icons.favorite_rounded,
            iconColor: const Color(0xFFE11D48),
            label: tr.get('likes_label'),
            value: '$_likeCount',
            subtext: tr.get('child_reactions'),
          ),
          const SizedBox(height: 16),

          // Specifications Container
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.tune_rounded,
                      size: 16,
                      color: AppColors.primaryDark,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      tr.get('content_specifications'),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildSpecRow(tr.get('target_age_category'), tr.getAgeBandDisplay(widget.ageBand ?? ageBand)),
                _buildSpecRow(tr.get('language'), language),
                _buildSpecRow(
                  tr.get('video_format'),
                  videoType == 'SHORT_FORM'
                      ? tr.get('short_form_vertical')
                      : tr.get('standard_horizontal'),
                ),
                if (durationSec > 0)
                  _buildSpecRow(tr.get('watch_time'), _formatDuration(durationSec)),
                if (createdAt != null && createdAt.isNotEmpty)
                  _buildSpecRow(tr.get('recently_posted'), _formatPostedTime(createdAt)),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildMetricCard({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
    required String subtext,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: iconColor),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtext,
            style: const TextStyle(
              fontSize: 10,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpecRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _PillTag extends StatelessWidget {
  final String label;
  const _PillTag({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
