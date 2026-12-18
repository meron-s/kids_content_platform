import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/widgets/age_band_badge.dart';
import '../../../../core/network/api_exceptions.dart';

class CreatorChannelScreen extends ConsumerStatefulWidget {
  final String creatorId;

  const CreatorChannelScreen({
    super.key,
    required this.creatorId,
  });

  @override
  ConsumerState<CreatorChannelScreen> createState() =>
      _CreatorChannelScreenState();
}

class _CreatorChannelScreenState extends ConsumerState<CreatorChannelScreen> {
  bool _isLoading = true;
  bool _isOpeningVideo = false;
  String? _errorMessage;
  Map<String, dynamic>? _channelData;
  String _videoFilter = 'ALL'; // ALL, LONG_FORM, SHORT

  @override
  void initState() {
    super.initState();
    _fetchChannelDetails();
  }

  Future<void> _fetchChannelDetails() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final repo = ref.read(creatorRepositoryProvider);
      final data = await repo.getPublicChannel(widget.creatorId);
      if (mounted) {
        setState(() {
          _channelData = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = ApiException.extractMessage(e);
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(appStringsProvider);
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;

    final bgColor = isDark ? const Color(0xFF121212) : AppColors.background;
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor =
        isDark ? const Color(0xFFB0B0B0) : AppColors.textSecondary;
    final borderColor = isDark ? const Color(0xFF2E2E2E) : AppColors.border;

    final creator = _channelData?['channel'] as Map<String, dynamic>? ??
        _channelData?['creator'] as Map<String, dynamic>?;
    final rawVideos = _channelData?['videos'] as List<dynamic>? ?? [];

    final rawDisplayName = creator?['displayName'] as String?;
    final displayName = (rawDisplayName != null && rawDisplayName.trim().isNotEmpty)
        ? rawDisplayName.trim()
        : tr.get('channel');

    final bio = (creator?['bio'] as String?)?.trim() ?? '';
    final creatorStatus = (creator?['status'] as String?)?.toUpperCase() ?? 'APPROVED';
    final isVerifiedCreator =
        creator?['isVerified'] == true ||
        (creatorStatus != 'REJECTED' && creatorStatus != 'SUSPENDED');
    final avatarUrl = creator?['avatarUrl'] as String?;
    final bannerUrl = creator?['bannerUrl'] as String?;
    final stats = creator?['stats'] as Map<String, dynamic>? ?? creator ?? {};

    final totalVideos =
        (stats['totalVideos'] as num?)?.toInt() ?? rawVideos.length;
    final totalViews = (stats['totalViews'] as num?)?.toInt() ?? 0;
    final totalLikes = (stats['totalLikes'] as num?)?.toInt() ?? 0;
    final totalWatchHours =
        (stats['totalWatchHours'] as num?)?.toDouble() ?? 0.0;

    final filteredVideos = rawVideos.where((v) {
      final map = v as Map<String, dynamic>;
      final type = (map['videoType'] as String? ?? 'LONG_FORM').toUpperCase();
      if (_videoFilter == 'LONG_FORM' && type != 'LONG_FORM') return false;
      if (_videoFilter == 'SHORT' && type != 'SHORT' && type != 'SHORT_FORM') {
        return false;
      }
      return true;
    }).toList();

    final cleanHandle = displayName.toLowerCase().replaceAll(RegExp(r'\s+'), '');

    return Scaffold(
      backgroundColor: bgColor,
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _errorMessage != null
              ? SafeArea(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: AppColors.accent,
                            size: 52,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            tr.get('failed_to_load_channel'),
                            style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: _fetchChannelDetails,
                            icon: const Icon(Icons.refresh_rounded),
                            label: Text(tr.get('try_again')),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: const Color(0xFF191D17),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : CustomScrollView(
                  slivers: [
                    // 1. Channel Banner & Overlapping Avatar (Clean Single Box Adapter)
                    SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Banner + Back Button + Floating Avatar
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              // Banner Image with subtle bottom rounded corners
                              Container(
                                height: 160,
                                width: double.infinity,
                                clipBehavior: Clip.antiAlias,
                                decoration: const BoxDecoration(
                                  borderRadius: BorderRadius.vertical(
                                    bottom: Radius.circular(20),
                                  ),
                                ),
                                child: (bannerUrl != null && bannerUrl.trim().isNotEmpty)
                                    ? Image.network(
                                        ApiEndpoints.resolveMediaUrl(bannerUrl),
                                        fit: BoxFit.cover,
                                        errorBuilder: (context, error, stackTrace) =>
                                            _defaultBannerGradient(isDark),
                                      )
                                    : _defaultBannerGradient(isDark),
                              ),

                              // Top Bar Controls: Back & Language
                              SafeArea(
                                bottom: false,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 8),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      // Back Button
                                      Material(
                                        color: Colors.black.withValues(alpha: 0.5),
                                        shape: const CircleBorder(),
                                        child: InkWell(
                                          customBorder: const CircleBorder(),
                                          onTap: () => context.pop(),
                                          child: const Padding(
                                            padding: EdgeInsets.all(8),
                                            child: Icon(
                                              Icons.arrow_back_rounded,
                                              color: Colors.white,
                                              size: 20,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              // Avatar placed cleanly overlapping the bottom of the banner
                              Positioned(
                                bottom: -38,
                                left: 20,
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: cardColor,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.18),
                                        blurRadius: 12,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: CircleAvatar(
                                    radius: 38,
                                    backgroundColor: AppColors.primaryLight,
                                    backgroundImage: (avatarUrl != null &&
                                            avatarUrl.trim().isNotEmpty)
                                        ? NetworkImage(
                                            ApiEndpoints.resolveMediaUrl(avatarUrl))
                                        : null,
                                    child: (avatarUrl == null ||
                                            avatarUrl.trim().isEmpty)
                                        ? Text(
                                            displayName.isNotEmpty
                                                ? displayName[0].toUpperCase()
                                                : 'C',
                                            style: const TextStyle(
                                              fontSize: 26,
                                              fontWeight: FontWeight.w900,
                                              color: AppColors.primaryDark,
                                            ),
                                          )
                                        : null,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          // Spacing for avatar overflow
                          const SizedBox(height: 48),

                          // Channel Details Card (Name, Verified badge, Handle, Bio, Safety)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Channel Name & Verified Tick
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        displayName,
                                        style: GoogleFonts.outfit(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 22,
                                          color: textColor,
                                          letterSpacing: -0.5,
                                        ),
                                      ),
                                    ),
                                    if (isVerifiedCreator) ...[
                                      const SizedBox(width: 8),
                                      const Icon(
                                        Icons.verified_rounded,
                                        color: AppColors.primaryDark,
                                        size: 22,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 4),

                                // Handle & Verification subtitle
                                Text(
                                  isVerifiedCreator
                                      ? '@$cleanHandle • ${tr.get('verified_creator')}'
                                      : '@$cleanHandle • ${tr.get('pending_review')}',
                                  style: GoogleFonts.outfit(
                                    fontSize: 13,
                                    color: subtextColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),

                                // Bio Description
                                if (bio.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  Text(
                                    bio,
                                    style: GoogleFonts.outfit(
                                      fontSize: 13,
                                      color: textColor.withValues(alpha: 0.88),
                                      height: 1.45,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 16),

                                // 2. Parent Safety Assurance Card
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF1B2A14)
                                        : const Color(0xFFF1F8EB),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: AppColors.primary
                                          .withValues(alpha: isDark ? 0.3 : 0.4),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: const BoxDecoration(
                                          color: AppColors.primaryDark,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.shield_rounded,
                                          color: Colors.white,
                                          size: 16,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              tr.get('child_safe_certified'),
                                              style: GoogleFonts.outfit(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.primaryDark,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              tr.get('parent_review_note'),
                                              style: GoogleFonts.outfit(
                                                fontSize: 11,
                                                color: isDark
                                                    ? const Color(0xFFCADBB7)
                                                    : const Color(0xFF436025),
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // 3. Channel Stats Overview
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 14),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF262626)
                                        : cardColor,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: borderColor),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                            alpha: isDark ? 0.2 : 0.03),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceAround,
                                    children: [
                                      _buildStatItem(
                                        icon: Icons.timer_rounded,
                                        label: tr.get('watch_hours'),
                                        value:
                                            '${totalWatchHours.toStringAsFixed(1)}h',
                                        accentColor: AppColors.primaryDark,
                                        textColor: textColor,
                                        subtextColor: subtextColor,
                                      ),
                                      _verticalDivider(borderColor),
                                      _buildStatItem(
                                        icon: Icons.video_collection_rounded,
                                        label: tr.get('videos'),
                                        value: '$totalVideos',
                                        accentColor: AppColors.secondary,
                                        textColor: textColor,
                                        subtextColor: subtextColor,
                                      ),
                                      _verticalDivider(borderColor),
                                      _buildStatItem(
                                        icon: Icons.visibility_rounded,
                                        label: tr.get('total_views'),
                                        value: '$totalViews',
                                        accentColor: AppColors.accent,
                                        textColor: textColor,
                                        subtextColor: subtextColor,
                                      ),
                                      _verticalDivider(borderColor),
                                      _buildStatItem(
                                        icon: Icons.favorite_rounded,
                                        label: tr.get('likes'),
                                        value: '$totalLikes',
                                        accentColor: Colors.pinkAccent,
                                        textColor: textColor,
                                        subtextColor: subtextColor,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // 4. Filter Chips Bar (All, Long Form, Shorts)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
                            child: Row(
                              children: [
                                _buildFilterChip(
                                  '${tr.get('all_videos')} ($totalVideos)',
                                  'ALL',
                                  isDark,
                                ),
                                const SizedBox(width: 8),
                                _buildFilterChip(
                                  tr.get('long_form'),
                                  'LONG_FORM',
                                  isDark,
                                ),
                                const SizedBox(width: 8),
                                _buildFilterChip(
                                  tr.get('shorts'),
                                  'SHORT',
                                  isDark,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 5. Video Cards Sliver
                    filteredVideos.isEmpty
                        ? SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 40),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.video_library_outlined,
                                      size: 52,
                                      color: subtextColor.withValues(alpha: 0.4),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      tr.get('no_videos_in_category'),
                                      style: TextStyle(
                                        color: subtextColor,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : SliverPadding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 4),
                            sliver: SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  final video = filteredVideos[index]
                                      as Map<String, dynamic>;
                                  return _buildVideoCard(
                                    video,
                                    displayName,
                                    avatarUrl,
                                    isDark,
                                    textColor,
                                    subtextColor,
                                    cardColor,
                                    borderColor,
                                    tr,
                                  );
                                },
                                childCount: filteredVideos.length,
                              ),
                            ),
                          ),

                    const SliverToBoxAdapter(
                      child: SizedBox(height: 40),
                    ),
                  ],
                ),
    );
  }

  Widget _defaultBannerGradient(bool isDark) {
    final baseColor = isDark ? const Color(0xFF1B211A) : const Color(0xFFE8F0DF);
    final accentColor = isDark
        ? Colors.white.withValues(alpha: 0.05)
        : const Color(0xFF4F6F36).withValues(alpha: 0.08);
    return Container(
      color: baseColor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: -28,
            top: -28,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accentColor,
              ),
            ),
          ),
          Positioned(
            left: -20,
            bottom: -44,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accentColor,
              ),
            ),
          ),
          Center(
            child: Icon(
              Icons.ondemand_video_outlined,
              color: isDark
                  ? Colors.white.withValues(alpha: 0.16)
                  : const Color(0xFF3A5228).withValues(alpha: 0.22),
              size: 40,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
    required Color accentColor,
    required Color textColor,
    required Color subtextColor,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: accentColor, size: 20),
        const SizedBox(height: 5),
        Text(
          value,
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.w900,
            fontSize: 14,
            color: textColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 10,
            color: subtextColor,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _verticalDivider(Color borderColor) {
    return Container(
      height: 32,
      width: 1,
      color: borderColor,
    );
  }

  Widget _buildFilterChip(String label, String value, bool isDark) {
    final isSelected = _videoFilter == value;
    return GestureDetector(
      onTap: () => setState(() => _videoFilter = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary
              : (isDark ? const Color(0xFF1E1E1E) : Colors.white),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : (isDark ? const Color(0xFF2E2E2E) : AppColors.border),
            width: isSelected ? 1.5 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected
                ? const Color(0xFF191D17)
                : (isDark ? Colors.white70 : AppColors.textPrimary),
          ),
        ),
      ),
    );
  }

  Widget _buildVideoCard(
    Map<String, dynamic> video,
    String creatorName,
    String? creatorAvatarUrl,
    bool isDark,
    Color textColor,
    Color subtextColor,
    Color cardColor,
    Color borderColor,
    AppStrings tr,
  ) {
    final title = video['title'] as String? ?? 'Untitled';
    final videoId = video['id'] as String? ?? '';
    final rawThumb = (video['thumbnailUrl'] as String?)?.isNotEmpty == true
        ? video['thumbnailUrl'] as String
        : (videoId.isNotEmpty
            ? 'http://${ApiEndpoints.activeHost}/api/v1/videos/$videoId/thumbnail'
            : '');
    final thumb = ApiEndpoints.resolveMediaUrl(rawThumb);
    final duration = video['duration'] as String? ?? '03:00';
    final views = video['views'] as String? ?? '0 views';
    final ageBand = video['ageBand'] as String? ?? 'PRESCHOOL';

    return GestureDetector(
      onTap: () async {
        if (_isOpeningVideo || !context.mounted) return;
        _isOpeningVideo = true;
        try {
          await context.push('/video-player', extra: {
            ...video,
            'creatorId': widget.creatorId,
            'channelName': creatorName,
            'channelAvatar': creatorAvatarUrl,
            'playbackUrl': video['playbackUrl'] as String? ??
                video['streamUrl'] as String? ??
                'http://${ApiEndpoints.activeHost}/api/v1/videos/${video['id']}/stream',
            'creator': {
              'id': widget.creatorId,
              'displayName': creatorName,
              'avatarUrl': creatorAvatarUrl,
            },
          });
        } finally {
          _isOpeningVideo = false;
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    thumb,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: isDark
                          ? const Color(0xFF262626)
                          : const Color(0xFFE0EAD7),
                      child: const Center(
                        child: Icon(
                          Icons.movie_rounded,
                          color: AppColors.primary,
                          size: 40,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        duration,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: AgeBandBadge(ageBand: ageBand),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: textColor,
                      height: 1.3,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        creatorName,
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: subtextColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        ' • ',
                        style: TextStyle(color: subtextColor, fontSize: 12),
                      ),
                      Text(
                        views,
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: subtextColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
