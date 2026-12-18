import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/widgets/age_band_badge.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  Timer? _debounceTimer;

  bool _isLoading = false;
  bool _isOpeningVideo = false;
  String _selectedFilter = 'ALL'; // ALL, VIDEOS, CHANNELS
  List<Map<String, dynamic>> _channels = [];
  List<Map<String, dynamic>> _videos = [];

  final List<String> _suggestedKeywords = [
    'ተረት',
    'ፊደል',
    'ቁጥር',
    'አኒሜሽን',
    'መዝሙር',
    'እንስሳት',
    'ሳይንስ',
  ];

  @override
  void initState() {
    super.initState();
    _searchFocusNode.requestFocus();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _onQueryChanged(String query) {
    _debounceTimer?.cancel();
    if (query.trim().isEmpty) {
      setState(() {
        _channels = [];
        _videos = [];
        _isLoading = false;
      });
      return;
    }

    _debounceTimer = Timer(const Duration(milliseconds: 350), () {
      _executeSearch(query.trim());
    });
  }

  Future<void> _executeSearch(String query) async {
    if (query.isEmpty) return;
    setState(() => _isLoading = true);

    try {
      final repo = ref.read(videoRepositoryProvider);
      final result = await repo.search(query: query);

      if (mounted) {
        setState(() {
          _channels = result.channels;
          _videos = result.videos;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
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
    final subtextColor = isDark ? const Color(0xFFB0B0B0) : AppColors.textSecondary;
    final borderColor = isDark ? const Color(0xFF2E2E2E) : AppColors.border;

    final hasResults = _channels.isNotEmpty || _videos.isNotEmpty;
    final isSearching = _searchController.text.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: cardColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => context.pop(),
        ),
        titleSpacing: 0,
        title: Container(
          height: 42,
          margin: const EdgeInsets.only(right: 16),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF3F7EE),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: borderColor),
          ),
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocusNode,
            cursorColor: AppColors.primary,
            style: TextStyle(color: textColor, fontSize: 14),
            onChanged: _onQueryChanged,
            onSubmitted: (val) => _executeSearch(val.trim()),
            decoration: InputDecoration(
              hintText: tr.get('search_placeholder'),
              hintStyle: TextStyle(color: subtextColor, fontSize: 13),
              prefixIcon: Icon(Icons.search_rounded, color: subtextColor, size: 20),
              suffixIcon: _searchController.text.isNotEmpty
                  ? GestureDetector(
                      onTap: () {
                        _searchController.clear();
                        _onQueryChanged('');
                      },
                      child: Icon(Icons.clear_rounded, color: subtextColor, size: 18),
                    )
                  : null,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
          ),
        ),
        bottom: isSearching && hasResults
            ? PreferredSize(
                preferredSize: const Size.fromHeight(44),
                child: Container(
                  color: cardColor,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  alignment: Alignment.centerLeft,
                  child: Row(
                    children: [
                      _buildFilterChip('${tr.get('all')} (${_channels.length + _videos.length})', 'ALL', isDark),
                      const SizedBox(width: 8),
                      _buildFilterChip('${tr.get('videos')} (${_videos.length})', 'VIDEOS', isDark),
                      const SizedBox(width: 8),
                      _buildFilterChip('${tr.get('channels')} (${_channels.length})', 'CHANNELS', isDark),
                    ],
                  ),
                ),
              )
            : null,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : !isSearching
              ? _buildSuggestionsView(tr, isDark, textColor, subtextColor, cardColor, borderColor)
              : !hasResults
                  ? _buildEmptyResultsView(tr, textColor, subtextColor)
                  : _buildResultsList(tr, isDark, textColor, subtextColor, cardColor, borderColor),
    );
  }

  Widget _buildFilterChip(String label, String value, bool isDark) {
    final isSelected = _selectedFilter == value;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : (isDark ? const Color(0xFF2A2A2A) : Colors.white),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.primary : (isDark ? const Color(0xFF3A3A3A) : AppColors.border),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
            color: isSelected ? const Color(0xFF191D17) : (isDark ? Colors.white70 : AppColors.textPrimary),
          ),
        ),
      ),
    );
  }

  Widget _buildSuggestionsView(
    AppStrings tr,
    bool isDark,
    Color textColor,
    Color subtextColor,
    Color cardColor,
    Color borderColor,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.trending_up_rounded, color: AppColors.primaryDark, size: 20),
              const SizedBox(width: 8),
              Text(
                tr.get('popular_topics'),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: textColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 10,
            children: _suggestedKeywords.map((tag) {
              return ActionChip(
                backgroundColor: cardColor,
                side: BorderSide(color: borderColor),
                label: Text(
                  '#$tag',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: isDark ? AppColors.primary : AppColors.primaryDark,
                    fontSize: 13,
                  ),
                ),
                onPressed: () {
                  _searchController.text = tag;
                  _executeSearch(tag);
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyResultsView(AppStrings tr, Color textColor, Color subtextColor) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search_off_rounded, size: 64, color: subtextColor.withValues(alpha: 0.4)),
          const SizedBox(height: 14),
          Text(
            tr.get('search_empty_title'),
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: textColor),
          ),
          const SizedBox(height: 6),
          Text(
            tr.get('search_empty_desc'),
            style: TextStyle(fontSize: 13, color: subtextColor),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsList(
    AppStrings tr,
    bool isDark,
    Color textColor,
    Color subtextColor,
    Color cardColor,
    Color borderColor,
  ) {
    final showChannels = _selectedFilter == 'ALL' || _selectedFilter == 'CHANNELS';
    final showVideos = _selectedFilter == 'ALL' || _selectedFilter == 'VIDEOS';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Channels Section
        if (showChannels && _channels.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                const Icon(Icons.account_box_rounded, color: AppColors.primaryDark, size: 18),
                const SizedBox(width: 6),
                Text(
                  tr.get('channels'),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: textColor,
                  ),
                ),
              ],
            ),
          ),
          ..._channels.map((channel) => _buildChannelCard(tr, channel, isDark, textColor, subtextColor, cardColor, borderColor)),
          if (showVideos && _videos.isNotEmpty) const SizedBox(height: 18),
        ],

        // Videos Section
        if (showVideos && _videos.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                const Icon(Icons.play_circle_fill_rounded, color: AppColors.primaryDark, size: 18),
                const SizedBox(width: 6),
                Text(
                  tr.get('videos'),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: textColor,
                  ),
                ),
              ],
            ),
          ),
          ..._videos.map((video) => _buildVideoCard(video, isDark, textColor, subtextColor, cardColor, borderColor)),
        ],
      ],
    );
  }

  Widget _buildChannelCard(
    AppStrings tr,
    Map<String, dynamic> channel,
    bool isDark,
    Color textColor,
    Color subtextColor,
    Color cardColor,
    Color borderColor,
  ) {
    final channelId = channel['id'] as String? ?? '';
    final displayName = channel['displayName'] as String? ?? tr.get('channel');
    final bio = channel['bio'] as String? ?? '';
    final avatarUrl = channel['avatarUrl'] as String?;
    final videoCount = (channel['videoCount'] as num?)?.toInt() ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          ClipOval(
            child: Container(
              width: 54,
              height: 54,
              color: AppColors.primary,
              child: avatarUrl != null && avatarUrl.isNotEmpty
                  ? Image.network(
                      ApiEndpoints.resolveMediaUrl(avatarUrl),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Center(
                        child: Text(
                          displayName.isNotEmpty ? displayName[0].toUpperCase() : 'C',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 20,
                            color: Color(0xFF191D17),
                          ),
                        ),
                      ),
                    )
                  : Center(
                      child: Text(
                        displayName.isNotEmpty ? displayName[0].toUpperCase() : 'C',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 20,
                          color: Color(0xFF191D17),
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        displayName,
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: textColor),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.check_circle_rounded, color: AppColors.primaryDark, size: 14),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '$videoCount ${tr.get('videos')}',
                  style: TextStyle(fontSize: 12, color: subtextColor, fontWeight: FontWeight.w500),
                ),
                if (bio.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    bio,
                    style: TextStyle(fontSize: 11, color: subtextColor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: const Color(0xFF191D17),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              elevation: 0,
            ),
            onPressed: () => context.push('/creator-channel/$channelId'),
            child: Text(
              tr.get('view_public_channel'),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoCard(
    Map<String, dynamic> video,
    bool isDark,
    Color textColor,
    Color subtextColor,
    Color cardColor,
    Color borderColor,
  ) {
    final title = video['title'] as String? ?? 'Untitled Video';
    final thumb = video['thumbnail'] as String? ?? video['thumbnailUrl'] as String? ?? '';
    final durSec = (video['durationSec'] as num?)?.toInt() ?? 0;
    String duration = (video['duration'] as String?) ?? '';
    if (duration.isEmpty || duration == '00:00') {
      if (durSec > 0) {
        final m = durSec ~/ 60;
        final s = durSec % 60;
        duration = '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
      } else {
        duration = '02:49';
      }
    }
    final views = video['views'] as String? ?? '0 views';
    final ageBand = video['ageBand'] as String? ?? 'PRESCHOOL';
    final creator = video['creator'] as Map<String, dynamic>? ?? {};
    final creatorName = creator['displayName'] as String? ?? 'Creator';

    return GestureDetector(
      onTap: () async {
        if (_isOpeningVideo || !context.mounted) return;
        _isOpeningVideo = true;
        try {
          await context.push('/video-player', extra: video);
        } finally {
          _isOpeningVideo = false;
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 16:9 Thumbnail
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    ApiEndpoints.resolveMediaUrl(thumb),
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: isDark ? const Color(0xFF262626) : const Color(0xFFE0EAD7),
                      child: const Center(
                        child: Icon(Icons.movie_rounded, color: AppColors.primary, size: 40),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        duration,
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: AgeBandBadge(ageBand: ageBand),
                  ),
                ],
              ),
            ),
            // Info Row
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: AppColors.primary,
                    child: Text(
                      creatorName.isNotEmpty ? creatorName[0].toUpperCase() : 'C',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFF191D17)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: textColor,
                            height: 1.25,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$creatorName • $views',
                          style: TextStyle(fontSize: 12, color: subtextColor),
                        ),
                      ],
                    ),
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
