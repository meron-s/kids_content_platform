import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/age_band_badge.dart';
import '../../../parent/presentation/providers/parent_provider.dart';

class ShortsScreen extends ConsumerStatefulWidget {
  final VoidCallback? onBackToHome;

  const ShortsScreen({
    super.key,
    this.onBackToHome,
  });

  @override
  ConsumerState<ShortsScreen> createState() => _ShortsScreenState();
}

class _ShortsScreenState extends ConsumerState<ShortsScreen> {
  late PageController _pageController;
  int _currentIndex = 0;
  bool _isLoading = true;
  bool _isGlobalMuted = false;
  List<Map<String, dynamic>> _shortsList = [];

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _fetchShorts();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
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

  Future<void> _fetchShorts() async {
    try {
      final activeChild = ref.read(parentProvider).activeChild;
      final videoRepo = ref.read(videoRepositoryProvider);
      final liveShorts = await videoRepo.getShortVideos(
        ageBand: activeChild?.ageBand,
      );

      if (mounted) {
        setState(() {
          _shortsList = liveShorts.where((v) {
            // 1. Strict Shorts type check (never show long videos in Shorts)
            final vType = (v['videoType'] as String? ?? 'SHORT_FORM').toUpperCase();
            if (vType == 'LONG_FORM') return false;

            // 2. Strict Age Safety check: Don't show if video posted is above child's age
            if (activeChild != null) {
              final videoAgeBand = (v['ageBand'] as String? ?? 'ALL').toUpperCase();
              if (!_isAgeEligible(activeChild.ageBand, videoAgeBand)) {
                return false;
              }
            }
            return true;
          }).toList();
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _shortsList = [];
          _isLoading = false;
        });
      }
    }
  }

  void _toggleGlobalMute() {
    setState(() {
      _isGlobalMuted = !_isGlobalMuted;
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(parentProvider.select((s) => s.activeChild?.id), (previous, next) {
      if (previous != next) {
        _fetchShorts();
      }
    });

    final tr = ref.watch(appStringsProvider);
    if (_isLoading) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
              ),
              const SizedBox(height: 16),
              Text(
                tr.get('loading_shorts'),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_shortsList.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            onPressed: () {
              if (widget.onBackToHome != null) {
                widget.onBackToHome!();
              } else if (context.canPop()) {
                context.pop();
              } else {
                context.go('/kids-home');
              }
            },
          ),
          title: Text(
            tr.get('shorts'),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: const BoxDecoration(
                    color: Colors.white10,
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(Icons.bolt_rounded, size: 48, color: AppColors.primary),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  tr.get('no_shorts_yet'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  tr.get('no_shorts_desc'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                if (widget.onBackToHome != null) ...[
                  const SizedBox(height: 24),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.textPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    ),
                    onPressed: widget.onBackToHome,
                    child: Text(
                      tr.get('back_to_home'),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        bottomNavigationBar: _buildShortsBottomNavBar(context),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Vertical PageView for TikTok/Shorts experience
          PageView.builder(
            controller: _pageController,
            scrollDirection: Axis.vertical,
            itemCount: _shortsList.length,
            onPageChanged: (index) {
              setState(() {
                _currentIndex = index;
              });
            },
            itemBuilder: (context, index) {
              final video = _shortsList[index];
              final isCurrent = index == _currentIndex;

              return _ShortVideoCard(
                key: ValueKey(video['id']),
                video: video,
                isCurrent: isCurrent,
                isMuted: _isGlobalMuted,
                onToggleMute: _toggleGlobalMute,
              );
            },
          ),

          // Top Header Bar Overlay
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.black54, Colors.transparent],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                      onPressed: () {
                        if (widget.onBackToHome != null) {
                          widget.onBackToHome!();
                        } else if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go('/kids-home');
                        }
                      },
                    ),
                    // Shorts Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.bolt_rounded, color: Colors.white, size: 16),
                          const SizedBox(width: 4),
                          Text(
                            tr.get('shorts'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildShortsBottomNavBar(context),
    );
  }

  Widget? _buildShortsBottomNavBar(BuildContext context) {
    if (widget.onBackToHome != null) return null;
    final tr = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF121212) : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.08),
            width: 0.8,
          ),
        ),
      ),
      child: BottomNavigationBar(
        currentIndex: 1,
        type: BottomNavigationBarType.fixed,
        backgroundColor: isDark ? const Color(0xFF121212) : Colors.white,
        elevation: 0,
        selectedItemColor: isDark ? AppColors.primary : AppColors.primaryDark,
        unselectedItemColor: isDark ? Colors.white60 : AppColors.textSecondary,
        selectedLabelStyle: GoogleFonts.outfit(
          fontWeight: FontWeight.w800,
          fontSize: 11,
        ),
        unselectedLabelStyle: GoogleFonts.outfit(
          fontWeight: FontWeight.w600,
          fontSize: 11,
        ),
        onTap: (index) async {
          if (index == 0) {
            context.go('/kids-home');
          } else if (index == 1) {
            // Already on shorts
          } else if (index == 2) {
            context.go('/kids-home?tab=favorites');
          } else if (index == 3) {
            if (context.mounted) {
              context.push('/parent-dashboard');
            }
          }
        },
        items: [
          BottomNavigationBarItem(
            icon: const Icon(Icons.home_rounded),
            label: tr.get('home'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.bolt_rounded),
            label: tr.get('shorts'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.favorite_rounded),
            label: tr.get('favorites'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.person_rounded),
            label: tr.get('parent'),
          ),
        ],
      ),
    );
  }
}

class _ShortVideoCard extends ConsumerStatefulWidget {
  final Map<String, dynamic> video;
  final bool isCurrent;
  final bool isMuted;
  final VoidCallback onToggleMute;

  const _ShortVideoCard({
    super.key,
    required this.video,
    required this.isCurrent,
    required this.isMuted,
    required this.onToggleMute,
  });

  @override
  ConsumerState<_ShortVideoCard> createState() => _ShortVideoCardState();
}

class _ShortVideoCardState extends ConsumerState<_ShortVideoCard>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _hasError = false;
  late bool _isFavorite;
  late int _likeCount;

  // Like heart pop animation
  late AnimationController _heartAnimController;
  late Animation<double> _heartScaleAnimation;
  bool _showCenterPlayPauseIcon = false;
  bool _centerIconIsPlay = false;
  Timer? _shortWatchTimer;

  void _startShortWatchTimer() {
    _shortWatchTimer?.cancel();
    _shortWatchTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (_controller != null && _controller!.value.isPlaying && mounted) {
        final id = widget.video['id'] as String?;
        if (id != null && id.isNotEmpty) {
          final pos = _controller!.value.position.inSeconds;
          final dur = _controller!.value.duration.inSeconds;
          ref.read(videoRepositoryProvider).updateWatchProgress(
            id,
            progressSec: pos > 0 ? pos : 4,
            durationSec: dur,
          ).then((res) {
            if (res != null && res['limitExceeded'] == true && mounted) {
              _controller?.pause();
              context.go('/child-lockout', extra: {
                'reason': 'DAILY_LIMIT_EXCEEDED',
                'dailyLimitMin': res['dailyLimitMin'],
                'watchedMin': (res['watchedSecToday'] as num?) != null
                    ? (res['watchedSecToday'] as num).toInt() ~/ 60
                    : null,
              });
            }
          });
        }
      }
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _isFavorite = widget.video['isFavorite'] as bool? ?? false;
    _likeCount = (widget.video['likes'] as num?)?.toInt() ?? 0;

    _heartAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _heartScaleAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.4), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.4, end: 1.0), weight: 50),
    ]).animate(_heartAnimController);

    if (widget.isCurrent) {
      _initPlayer();
    }
  }

  @override
  void didUpdateWidget(covariant _ShortVideoCard oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.isCurrent && !oldWidget.isCurrent) {
      if (_controller != null && _isInitialized) {
        _controller!.setVolume(widget.isMuted ? 0.0 : 1.0);
        _controller!.play();
      } else {
        _initPlayer();
      }
    } else if (!widget.isCurrent && oldWidget.isCurrent) {
      _controller?.pause();
    }

    if (widget.isMuted != oldWidget.isMuted && _controller != null) {
      _controller!.setVolume(widget.isMuted ? 0.0 : 1.0);
    }
  }

  Future<void> _initPlayer() async {
    final streamUrl = widget.video['streamUrl'] as String? ?? '';
    if (streamUrl.isEmpty) {
      setState(() => _hasError = true);
      return;
    }

    try {
      final uri = Uri.parse(streamUrl);
      final controller = VideoPlayerController.networkUrl(uri);
      _controller = controller;

      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      await controller.setLooping(true);
      await controller.setVolume(widget.isMuted ? 0.0 : 1.0);

      if (widget.isCurrent) {
        await controller.play();
        _startShortWatchTimer();
        setState(() {
          _isInitialized = true;
        });
      } else {
        setState(() {
          _isInitialized = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _hasError = true;
        });
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      try {
        _controller?.pause();
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _shortWatchTimer?.cancel();
    try {
      _controller?.pause();
    } catch (_) {}
    _heartAnimController.dispose();
    _controller?.dispose();
    super.dispose();
  }

  void _togglePlayPause() {
    if (_controller == null || !_isInitialized) return;

    if (_controller!.value.isPlaying) {
      _controller!.pause();
      setState(() {
        _showCenterPlayPauseIcon = true;
        _centerIconIsPlay = false;
      });
    } else {
      _controller!.play();
      setState(() {
        _showCenterPlayPauseIcon = true;
        _centerIconIsPlay = true;
      });
    }

    Future.delayed(const Duration(milliseconds: 650), () {
      if (mounted) {
        setState(() => _showCenterPlayPauseIcon = false);
      }
    });
  }

  Future<void> _handleFavoriteToggle() async {
    _heartAnimController.forward(from: 0.0);
    final prevFav = _isFavorite;
    final prevCount = _likeCount;

    setState(() {
      _isFavorite = !_isFavorite;
      _likeCount += _isFavorite ? 1 : -1;
    });

    try {
      final videoId = widget.video['id'] as String? ?? '';
      if (videoId.isNotEmpty) {
        final videoRepo = ref.read(videoRepositoryProvider);
        final result = await videoRepo.toggleFavorite(videoId);
        if (mounted) {
          setState(() {
            _isFavorite = result.isFavorite;
            _likeCount = result.totalLikes;
          });
        }
      }
    } catch (_) {
      // Revert optimistic update on hard error
      if (mounted) {
        setState(() {
          _isFavorite = prevFav;
          _likeCount = prevCount;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(appStringsProvider);
    final video = widget.video;
    final thumb = video['thumbnail'] as String? ?? '';
    final creatorId = (video['creatorId'] as String?) ??
        (video['creator'] is Map ? (video['creator'] as Map)['id'] as String? : null) ??
        (video['channelId'] as String?);
    final channelName = video['channelName'] as String? ?? 'Ethio Kids';
    final isCreatorVerified =
        video['channelVerified'] == true ||
        (video['creator'] is Map &&
            ((video['creator'] as Map)['isVerified'] == true ||
                (video['creator'] as Map)['status'] == 'APPROVED'));
    final channelAvatarRaw = video['channelAvatar'] as String? ??
        (video['creator'] is Map ? (video['creator'] as Map)['avatarUrl'] as String? : null) ??
        '';
    final channelAvatar = ApiEndpoints.resolveMediaUrl(channelAvatarRaw);
    final title = video['title'] as String? ?? '';
    final ageBand = video['ageBand'] as String? ?? 'PRESCHOOL';
    final tags = (video['tags'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];

    return GestureDetector(
      onTap: _togglePlayPause,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Video Layer or Fallback Thumbnail
          if (_isInitialized && _controller != null && !_hasError)
            Center(
              child: FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(
                  width: _controller!.value.size.width,
                  height: _controller!.value.size.height,
                  child: VideoPlayer(_controller!),
                ),
              ),
            )
          else
            Image.network(
              thumb,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                color: Colors.grey.shade900,
                child: const Icon(Icons.movie_rounded, color: Colors.white24, size: 64),
              ),
            ),

          // 2. Loading Indicator if buffering
          if (!_isInitialized && !_hasError)
            Container(
              color: Colors.black26,
              child: const Center(
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                ),
              ),
            ),

          // 3. Center Play/Pause Indicator Pop
          if (_showCenterPlayPauseIcon)
            Center(
              child: AnimatedOpacity(
                opacity: _showCenterPlayPauseIcon ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 200),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _centerIconIsPlay ? Icons.play_arrow_rounded : Icons.pause_rounded,
                    color: Colors.white,
                    size: 48,
                  ),
                ),
              ),
            ),

          // 4. Subtle Dark Gradient Overlays (Top and Bottom)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 260,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.transparent, Colors.black87],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),

          // 5. Right Action Bar (Heart, Mute)
          Positioned(
            right: 14,
            bottom: 40,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Favorite / Like Button with bounce
                GestureDetector(
                  onTap: _handleFavoriteToggle,
                  child: Column(
                    children: [
                      ScaleTransition(
                        scale: _heartScaleAnimation,
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.black38,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _isFavorite
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            color: _isFavorite ? Colors.redAccent : Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$_likeCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          shadows: [
                            Shadow(color: Colors.black87, blurRadius: 4),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Sound / Mute Toggle
                GestureDetector(
                  onTap: widget.onToggleMute,
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.black38,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          widget.isMuted
                              ? Icons.volume_off_rounded
                              : Icons.volume_up_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.isMuted ? tr.get('mute') : tr.get('audio'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          shadows: [Shadow(color: Colors.black87, blurRadius: 4)],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 6. Bottom Information Details (Creator, Title, Tags, Age Badge)
          Positioned(
            left: 16,
            right: 80,
            bottom: 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Creator Studio Row
                GestureDetector(
                  onTap: () {
                    if (creatorId != null && creatorId.isNotEmpty) {
                      context.push('/creator-channel/$creatorId');
                    }
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    children: [
                      ClipOval(
                        child: Container(
                          width: 32,
                          height: 32,
                          color: Colors.white24,
                          child: channelAvatar.isNotEmpty
                              ? Image.network(
                                  channelAvatar,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const Icon(
                                    Icons.person,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                )
                              : const Icon(Icons.person, color: Colors.white, size: 16),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          channelName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            shadows: [
                              Shadow(color: Colors.black87, blurRadius: 4),
                            ],
                          ),
                        ),
                      ),
                      if (isCreatorVerified) ...[
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.verified_rounded,
                          color: AppColors.primary,
                          size: 15,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // Video Title
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                    shadows: [
                      Shadow(color: Colors.black87, blurRadius: 4),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // Age Band & Hashtags
                Row(
                  children: [
                    AgeBandBadge(ageBand: ageBand),
                    const SizedBox(width: 8),
                    if (tags.isNotEmpty)
                      Expanded(
                        child: Text(
                          tags.join(' '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.amber.shade200,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            shadows: const [
                              Shadow(color: Colors.black87, blurRadius: 4),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // 7. Video Progress Bar along Bottom Edge
          if (_isInitialized && _controller != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: VideoProgressIndicator(
                _controller!,
                allowScrubbing: true,
                colors: VideoProgressColors(
                  playedColor: AppColors.primary,
                  bufferedColor: Colors.white30,
                  backgroundColor: Colors.black26,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
