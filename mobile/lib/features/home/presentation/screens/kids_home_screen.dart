import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/age_band_badge.dart';
import '../../../../core/widgets/shimmer_skeleton.dart';
import '../../../parent/data/models/child_profile_model.dart';
import '../../../parent/presentation/providers/parent_provider.dart';
import '../../../shorts/presentation/screens/shorts_screen.dart';

class KidsHomeScreen extends ConsumerStatefulWidget {
  final int initialTabIndex;
  const KidsHomeScreen({super.key, this.initialTabIndex = 0});

  @override
  ConsumerState<KidsHomeScreen> createState() => _KidsHomeScreenState();
}

class _KidsHomeScreenState extends ConsumerState<KidsHomeScreen> {
  int _selectedCategoryIndex = 0;
  late int _bottomNavIndex;
  List<Map<String, dynamic>> _favorites = [];
  bool _isLoadingFavorites = false;
  bool _isInitialLoading = true;
  bool _isLoadingCategories = true;
  bool _isRefreshing = false;
  bool _isOpeningVideo = false;
  List<Map<String, dynamic>> _categories = [
    {'id': 'ALL', 'name': 'All'},
  ];
  List<Map<String, dynamic>> _liveVideos = [];

  @override
  void initState() {
    super.initState();
    _bottomNavIndex = widget.initialTabIndex;
    _loadInitialData();
    if (_bottomNavIndex == 2) {
      _fetchFavorites();
    }
  }

  Future<void> _loadInitialData() async {
    try {
      await Future.wait([
        _fetchCategories(),
        _fetchPublishedVideos(),
      ]);
    } finally {
      if (mounted) {
        setState(() {
          _isInitialLoading = false;
          _isLoadingCategories = false;
        });
      }
    }
  }

  Future<void> _handleRefresh() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    try {
      await Future.wait([
        _fetchCategories(),
        _fetchPublishedVideos(),
        _fetchFavorites(),
        ref.read(parentProvider.notifier).loadChildren(),
      ]);
    } catch (_) {
      // Non-blocking
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  Future<void> _fetchCategories() async {
    try {
      final videoRepo = ref.read(videoRepositoryProvider);
      final cats = await videoRepo.getCategories();
      if (mounted && cats.isNotEmpty) {
        setState(() {
          _categories = [
            {'id': 'ALL', 'name': 'All'},
            ...cats,
          ];
        });
      }
    } catch (_) {
      // Keep default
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

  Future<void> _fetchPublishedVideos() async {
    try {
      final activeChild = ref.read(parentProvider).activeChild;
      final videoRepo = ref.read(videoRepositoryProvider);
      final list = await videoRepo.getPublishedVideos(
        ageBand: activeChild?.ageBand,
        videoType: 'LONG_FORM',
      );
      if (mounted) {
        setState(() {
          _liveVideos = list;
        });
      }
    } catch (_) {
      // Non-blocking
    }
  }

  Future<void> _fetchFavorites({bool showLoading = true}) async {
    if (showLoading) {
      setState(() => _isLoadingFavorites = true);
    }
    try {
      final videoRepo = ref.read(videoRepositoryProvider);
      final favs = await videoRepo.getFavoriteVideos();
      if (mounted) {
        setState(() {
          _favorites = favs;
          _isLoadingFavorites = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingFavorites = false);
      }
    }
  }

  List<Map<String, dynamic>> get _allVideos {
    final parentState = ref.watch(parentProvider);
    final activeChild = parentState.activeChild;

    return _liveVideos.where((v) {
      // 1. Strict Long-Form filter for Home: Never show shorts in Home
      final vType = (v['videoType'] as String? ?? 'LONG_FORM').toUpperCase();
      if (vType == 'SHORT_FORM') return false;

      // 2. Strict Age Safety filter: Never show videos classified above child's age
      if (activeChild != null) {
        final videoAgeBand = (v['ageBand'] as String? ?? 'ALL').toUpperCase();
        if (!_isAgeEligible(activeChild.ageBand, videoAgeBand)) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  List<Map<String, dynamic>> get _filteredVideos {
    if (_selectedCategoryIndex == 0 || _selectedCategoryIndex >= _categories.length) {
      return _allVideos;
    }
    final cat = _categories[_selectedCategoryIndex];
    final catId = (cat['id'] as String? ?? '').trim();
    final catName = (cat['name'] as String? ?? '').trim();
    return _allVideos.where((v) {
      final vCatId = (v['categoryId'] as String? ?? '').trim();
      final vCatName = (v['category'] as String? ?? '').trim();
      if (catId.isNotEmpty && catId != 'ALL' && vCatId.isNotEmpty) {
        return vCatId == catId;
      }
      return vCatName == catName;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(parentProvider.select((s) => s.activeChild?.id), (previous, next) {
      if (previous != next) {
        setState(() => _isInitialLoading = true);
        _fetchPublishedVideos().whenComplete(() {
          if (mounted) setState(() => _isInitialLoading = false);
        });
        _fetchFavorites();
      }
    });

    final tr = ref.watch(appStringsProvider);
    final parentState = ref.watch(parentProvider);
    final activeChild = parentState.activeChild;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    Widget bodyContent;
    if (_bottomNavIndex == 1) {
      // 1. Full-screen Shorts Vertical Swipe Feed
      bodyContent = ShortsScreen(
        onBackToHome: () => setState(() => _bottomNavIndex = 0),
      );
    } else if (_bottomNavIndex == 2) {
      // 2. Child Saved Favorites View
      bodyContent = _buildFavoritesView(context);
    } else {
      // 3. Dynamic Kids Home / Catalog
      bodyContent = SafeArea(
        child: Column(
          children: [
            // YouTube Kids Top App Bar (Themed with Sky Blue Accent)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryDark.withValues(alpha: isDark ? 0.12 : 0.07),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
                child: Row(
                  children: [
                    // YouTube Kids Brand Pill (Clickable to Refresh)
                    GestureDetector(
                      onTap: _isRefreshing ? null : _handleRefresh,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppColors.primary, AppColors.secondary],
                          ),
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.play_arrow_rounded,
                              color: AppColors.textPrimary,
                              size: 22,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              tr.get('kids'),
                              style: GoogleFonts.outfit(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w900,
                                fontSize: 14,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: _isRefreshing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: AppColors.primaryDark,
                              ),
                            )
                          : Icon(
                              Icons.refresh_rounded,
                              color: theme.colorScheme.onSurface,
                            ),
                      tooltip: tr.get('refresh'),
                      onPressed: _isRefreshing ? null : _handleRefresh,
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.search_rounded,
                        color: theme.colorScheme.onSurface,
                      ),
                      tooltip: tr.get('search_videos_tooltip'),
                      onPressed: () => context.push('/search'),
                    ),
                    _buildChildAvatarWidget(activeChild),
                  ],
                ),
            ),

            // YouTube Kids Category Pills Bar
            Container(
              height: 54,
              padding: const EdgeInsets.symmetric(vertical: 6),
              color: theme.scaffoldBackgroundColor,
              child: (_isLoadingCategories && _categories.length <= 1)
                  ? ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: 5,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, index) => ShimmerBox(
                        width: index == 0 ? 58 : 92,
                        height: 36,
                        borderRadius: 20,
                      ),
                    )
                  : ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _categories.length,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final isSelected = _selectedCategoryIndex == index;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedCategoryIndex = index),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.primary : theme.cardColor,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected
                              ? Colors.transparent
                              : (isDark ? Colors.white12 : AppColors.border),
                          width: 1.2,
                        ),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.35,
                                  ),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      child: Center(
                        child: Text(
                          _formatCategoryTitle(
                            _categories[index]['name'] as String? ?? '',
                            tr,
                          ),
                          style: GoogleFonts.outfit(
                            color: isSelected
                                ? AppColors.textPrimary
                                : theme.colorScheme.onSurface,
                            fontWeight: isSelected
                                ? FontWeight.w800
                                : FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // YouTube Kids Video Grid / Feed
            Expanded(
              child: RefreshIndicator(
                onRefresh: _handleRefresh,
                color: AppColors.primaryDark,
                backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                child: (_isInitialLoading && _liveVideos.isEmpty)
                    ? const KidsHomeFeedSkeleton()
                    : _filteredVideos.isEmpty
                    ? LayoutBuilder(
                        builder: (context, constraints) => SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: constraints.maxHeight,
                            ),
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 32),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 72,
                                      height: 72,
                                      decoration: const BoxDecoration(
                                        color: AppColors.primaryLight,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Center(
                                        child: Icon(
                                          Icons.movie_creation_outlined,
                                          size: 36,
                                          color: AppColors.primaryDark,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Text(
                                      tr.get('no_videos_in_category'),
                                      style: GoogleFonts.outfit(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      tr.get('new_videos_soon'),
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.outfit(
                                        fontSize: 12,
                                        color: theme.colorScheme.onSurface
                                            .withValues(alpha: 0.6),
                                        height: 1.4,
                                      ),
                                    ),
                                    const SizedBox(height: 18),
                                    OutlinedButton.icon(
                                      onPressed: _isRefreshing ? null : _handleRefresh,
                                      icon: _isRefreshing
                                          ? const SizedBox(
                                              width: 14,
                                              height: 14,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: AppColors.primaryDark,
                                              ),
                                            )
                                          : const Icon(Icons.refresh_rounded, size: 18),
                                      label: Text(
                                        tr.get('refresh'),
                                        style: GoogleFonts.outfit(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.primaryDark,
                                        side: const BorderSide(color: AppColors.primary),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 18,
                                          vertical: 10,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                        itemCount: _filteredVideos.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 16),
                        itemBuilder: (context, index) {
                          final video = _filteredVideos[index];
                          return _buildYouTubeKidsVideoCard(context, video);
                        },
                      ),
              ),
            ),
          ],
        ),
      );
    }

    final barBg = theme.bottomNavigationBarTheme.backgroundColor ??
        (isDark ? const Color(0xFF161616) : Colors.white);
    final unselectedCol = isDark ? Colors.white54 : AppColors.textSecondary;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: bodyContent,

      // YouTube Kids Bottom Navigation Bar
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: barBg,
          border: Border(
            top: BorderSide(
              color: isDark ? Colors.white12 : AppColors.border,
              width: 0.8,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.04),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: BottomNavigationBar(
          currentIndex: _bottomNavIndex,
          type: BottomNavigationBarType.fixed,
          backgroundColor: barBg,
          elevation: 0,
          selectedItemColor: isDark ? AppColors.primary : AppColors.primaryDark,
          unselectedItemColor: unselectedCol,
          selectedLabelStyle: GoogleFonts.outfit(
            fontWeight: FontWeight.w800,
            fontSize: 11,
          ),
          unselectedLabelStyle: GoogleFonts.outfit(
            fontWeight: FontWeight.w600,
            fontSize: 11,
          ),
          onTap: (index) {
            if (index == 3) {
              // Parent Lock Gate
              _showParentGate(context);
            } else if (index == 2) {
              // Favorites Tab
              setState(() => _bottomNavIndex = 2);
              _fetchFavorites();
            } else if (index == 0) {
              setState(() {
                _bottomNavIndex = 0;
                _selectedCategoryIndex = 0;
              });
            } else {
              setState(() => _bottomNavIndex = index);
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
      ),
    );
  }

  Widget _buildChildAvatarWidget(ChildProfileModel? activeChild) {
    final avatarUrl = activeChild?.avatarUrl?.trim() ?? '';
    final hasAvatar = avatarUrl.isNotEmpty;

    return GestureDetector(
      onTap: () => _handleChangeChild(context),
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: const BoxDecoration(
          color: Color(0xFFFFD166),
          shape: BoxShape.circle,
        ),
        child: ClipOval(
          child: Container(
            width: 34,
            height: 34,
            color: Colors.white,
            child: hasAvatar
                ? Image.network(
                    ApiEndpoints.resolveUrl(avatarUrl),
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Center(
                      child: Text(
                        (activeChild?.nickname.isNotEmpty ?? false)
                            ? activeChild!.nickname[0].toUpperCase()
                            : 'K',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  )
                : Center(
                    child: Text(
                      (activeChild?.nickname.isNotEmpty ?? false)
                          ? activeChild!.nickname[0].toUpperCase()
                          : 'K',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleChangeChild(BuildContext context) async {
    if (context.mounted) {
      context.go('/select-child');
    }
  }

  Widget _buildFavoritesView(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tr = ref.watch(appStringsProvider);
    final parentState = ref.watch(parentProvider);
    final activeChild = parentState.activeChild;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Bar - Matches Kids Home Top Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: theme.scaffoldBackgroundColor,
            child: Row(
              children: [
                // Heart Favorites Brand Pill
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.redAccent.withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.favorite_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        tr.get('favorites'),
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: Icon(
                    Icons.refresh_rounded,
                    color: theme.colorScheme.onSurface,
                  ),
                  onPressed: _fetchFavorites,
                  tooltip: tr.get('refresh'),
                ),
                IconButton(
                  icon: Icon(
                    Icons.search_rounded,
                    color: theme.colorScheme.onSurface,
                  ),
                  tooltip: tr.get('search_videos_tooltip'),
                  onPressed: () => context.push('/search'),
                ),
                _buildChildAvatarWidget(activeChild),
              ],
            ),
          ),

          // Content
          Expanded(
            child: (_isLoadingFavorites && _favorites.isEmpty)
                ? const KidsHomeFeedSkeleton()
                : RefreshIndicator(
                    onRefresh: _fetchFavorites,
                    color: AppColors.primaryDark,
                    backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                    child: _favorites.isEmpty
                        ? LayoutBuilder(
                            builder: (context, constraints) => SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(
                                parent: BouncingScrollPhysics(),
                              ),
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minHeight: constraints.maxHeight,
                                ),
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 32),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 90,
                                          height: 90,
                                          decoration: BoxDecoration(
                                            color: Colors.red.withValues(alpha: 0.1),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Center(
                                            child: Icon(
                                              Icons.favorite_border_rounded,
                                              size: 48,
                                              color: Colors.redAccent,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 18),
                                        Text(
                                          tr.get('no_favorites_title'),
                                          style: GoogleFonts.outfit(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w800,
                                            color: theme.colorScheme.onSurface,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          tr.get('no_favorites_desc'),
                                          textAlign: TextAlign.center,
                                          style: GoogleFonts.outfit(
                                            fontSize: 13,
                                            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                                            height: 1.4,
                                          ),
                                        ),
                                        const SizedBox(height: 20),
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppColors.primary,
                                            foregroundColor: AppColors.textPrimary,
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(20),
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 20,
                                              vertical: 10,
                                            ),
                                          ),
                                          onPressed: () => setState(() => _bottomNavIndex = 0),
                                          child: Text(
                                            tr.get('explore_videos'),
                                            style: GoogleFonts.outfit(fontWeight: FontWeight.w800),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 16,
                            ),
                            itemCount: _favorites.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(height: 14),
                            itemBuilder: (context, index) {
                              final video = _favorites[index];
                              return _buildYouTubeKidsVideoCard(context, video);
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildYouTubeKidsVideoCard(
    BuildContext context,
    Map<String, dynamic> video,
  ) {
    final tr = ref.read(appStringsProvider);
    final videoId = (video['id'] as String?) ?? '';
    final title = (video['title'] as String?) ?? tr.get('untitled_video');
    final thumbRaw = (video['thumbnail'] as String?) ??
        (video['thumbnailUrl'] as String?) ??
        ApiEndpoints.resolveUrl('/api/v1/videos/$videoId/thumbnail');
    final thumb = ApiEndpoints.resolveUrl(thumbRaw);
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
    final creatorId = (video['creatorId'] as String?) ??
        (video['creator'] is Map ? (video['creator'] as Map)['id'] as String? : null) ??
        (video['channelId'] as String?);
    final channelName = (video['channelName'] as String?) ??
        (video['creator'] is Map ? (video['creator'] as Map)['displayName'] as String? : null) ??
        'Ethio Kids Studio';
    final channelAvatarRaw = (video['channelAvatar'] as String?) ??
        (video['creator'] is Map ? (video['creator'] as Map)['avatarUrl'] as String? : null) ??
        'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=200';
    final channelAvatar = ApiEndpoints.resolveMediaUrl(channelAvatarRaw);
    final views = (video['views'] as String?) ?? tr.get('zero_views');
    final ageBand = (video['ageBand'] as String?) ?? 'PRESCHOOL';

    return GestureDetector(
      onTap: () => _playVideo(context, video),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.white12
                : AppColors.border.withValues(alpha: 0.8),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: Theme.of(context).brightness == Brightness.dark ? 0.25 : 0.05,
              ),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 16:9 Thumbnail Stack with Play Icon & Duration Badge
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    thumb,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: AppColors.primaryLight,
                      child: const Center(
                        child: Icon(
                          Icons.movie_outlined,
                          size: 48,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ),
                  ),
                  // Frosted / Translucent Centered Play Button
                  Center(
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white38, width: 2),
                      ),
                      child: const Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 38,
                      ),
                    ),
                  ),
                  // Premium Crown Badge (Top Left Corner)
                  if ((video['monetization'] as String? ?? '').toUpperCase() == 'PREMIUM')
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFFB300), Color(0xFFFF8F00)],
                          ),
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.35),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.workspace_premium_rounded, size: 14, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              tr.get('premium_badge'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  // Duration Pill (Bottom Right Corner)
                  Positioned(
                    bottom: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(6),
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
                ],
              ),
            ),

            // Video Details Row (Avatar, Title, Channel, Age Band)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Channel Avatar
                  GestureDetector(
                    onTap: () {
                      if (creatorId != null && creatorId.isNotEmpty) {
                        context.push('/creator-channel/$creatorId');
                      }
                    },
                    child: ClipOval(
                      child: Container(
                        width: 40,
                        height: 40,
                        color: AppColors.primaryLight,
                        child: Image.network(
                          channelAvatar,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Center(
                            child: Text(
                              channelName.isNotEmpty ? channelName[0].toUpperCase() : 'E',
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
                  const SizedBox(width: 12),
                  // Title & Metadata Column
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Theme.of(context).colorScheme.onSurface,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 4),
                        GestureDetector(
                          onTap: () {
                            if (creatorId != null && creatorId.isNotEmpty) {
                              context.push('/creator-channel/$creatorId');
                            }
                          },
                          child: Text(
                            '$channelName • $views',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        AgeBandBadge(ageBand: ageBand),
                      ],
                    ),
                  ),
                  // Overflow Action Icon
                  IconButton(
                    icon: Icon(
                      Icons.more_vert_rounded,
                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                      size: 20,
                    ),
                    onPressed: () {
                      _showVideoOptionsMenu(context, video);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showVideoOptionsMenu(BuildContext context, Map<String, dynamic> video) {
    final tr = ref.read(appStringsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: theme.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.flag_rounded,
                    color: Colors.redAccent,
                    size: 22,
                  ),
                ),
                title: Text(
                  tr.get('report_this_video'),
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                subtitle: Text(
                  tr.get('inappropriate_content_safety'),
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _showReportDialog(context, video);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showReportDialog(BuildContext context, Map<String, dynamic> video) {
    final tr = ref.read(appStringsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final videoId = (video['id'] as String?) ?? '';
    final videoTitle = (video['title'] as String?) ?? 'Video';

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
                              tr.get('report_this_video'),
                              style: GoogleFonts.outfit(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                            Text(
                              videoTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close_rounded, color: theme.colorScheme.onSurface),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    tr.get('what_is_issue'),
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
                              : (isDark ? const Color(0xFF222222) : AppColors.surfaceSubtle),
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
                                  : theme.colorScheme.onSurface.withValues(alpha: 0.5),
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
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
                      ),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF222222) : AppColors.surfaceSubtle,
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
                            if (videoId.isNotEmpty) {
                              await ref
                                  .read(videoRepositoryProvider)
                                  .reportVideo(
                                    videoId: videoId,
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

  String _formatCategoryTitle(String raw, AppStrings tr) {
    final useAmharicField = tr.language == 'am';
    if (raw == 'All') return tr.get('all');
    try {
      if (raw.startsWith('{') && raw.endsWith('}')) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          if (useAmharicField && decoded['am'] != null && decoded['am'].toString().isNotEmpty) {
            return decoded['am'].toString();
          }
          if (!useAmharicField && decoded['en'] != null && decoded['en'].toString().isNotEmpty) {
            return decoded['en'].toString();
          }
        }
      }
    } catch (_) {}
    final match = RegExp(r'^(.+?)\s*\((.+?)\)$').firstMatch(raw);
    if (match != null) {
      final p1 = match.group(1)!.trim();
      final p2 = match.group(2)!.trim();
      final hasEthiopic1 = RegExp(r'[\u1200-\u137F]').hasMatch(p1);
      return useAmharicField ? (hasEthiopic1 ? p1 : p2) : (hasEthiopic1 ? p2 : p1);
    }
    return raw;
  }

  void _showParentGate(BuildContext context) {
    if (context.mounted) {
      context.push('/parent-dashboard');
    }
  }

  Future<void> _playVideo(
    BuildContext context,
    Map<String, dynamic> video,
  ) async {
    if (_isOpeningVideo || !context.mounted) return;
    _isOpeningVideo = true;

    try {
      final videoId = video['id'] as String? ?? '';
      final title = video['title'] as String? ?? 'Video';
      final rawUrl = (video['playbackUrl'] as String?) ??
          (video['streamUrl'] as String?) ??
          ApiEndpoints.resolveUrl('/api/v1/videos/$videoId/stream');
      final playbackUrl = ApiEndpoints.resolveUrl(rawUrl);

      final effectiveCreatorId = (video['creatorId'] as String?) ??
          (video['creator'] is Map ? (video['creator'] as Map)['id'] as String? : null) ??
          (video['channelId'] as String?);
      final effectiveChannelName = (video['channelName'] as String?) ??
          (video['creator'] is Map ? (video['creator'] as Map)['displayName'] as String? : null) ??
          'Ethio Kids Creator';
      final effectiveChannelAvatar = (video['channelAvatar'] as String?) ??
          (video['creator'] is Map ? (video['creator'] as Map)['avatarUrl'] as String? : null) ??
          '';

      final durSec = (video['durationSec'] as num?)?.toInt() ?? 0;

      if (context.mounted) {
        await context.push(
          '/video-player',
          extra: {
            'id': videoId,
            'videoId': videoId,
            'creatorId': effectiveCreatorId,
            'channelId': effectiveCreatorId,
            'creator': video['creator'] ??
                (effectiveCreatorId != null
                    ? {
                        'id': effectiveCreatorId,
                        'displayName': effectiveChannelName,
                        'avatarUrl': effectiveChannelAvatar,
                      }
                    : null),
            'playbackUrl': playbackUrl,
            'title': title,
            'description': video['description'] as String? ?? '',
            'publishedAt': video['publishedAt'] as String? ?? '',
            'views': video['views'] as String? ?? '0 views',
            'likes': (video['likes'] as num?)?.toInt() ?? 0,
            'isFavorite': video['isFavorite'] as bool? ?? false,
            'durationSeconds': durSec,
            'durationSec': durSec,
            'channelName': effectiveChannelName,
            'channelAvatar': effectiveChannelAvatar,
            'ageBand': video['ageBand'] as String? ?? 'PRESCHOOL',
            'tags': video['tags'] as List<String>? ?? [],
          },
        );
        if (mounted) {
          _fetchPublishedVideos();
          _fetchFavorites(showLoading: false);
        }
      }
    } finally {
      _isOpeningVideo = false;
    }
  }
}
