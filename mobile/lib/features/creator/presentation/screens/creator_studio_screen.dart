import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/localization/app_language_provider.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/widgets/age_band_badge.dart';
import '../../../../core/widgets/kid_button.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/models/creator_ledger_model.dart';
import '../../data/models/creator_video_model.dart';
import '../providers/creator_provider.dart';
import '../widgets/creator_payout_fields.dart';
import 'creator_payout_modal.dart';
import 'creator_stats_screen.dart';
// import 'creator_verification_modal.dart'; // National ID KYC modal commented out

class CreatorStudioScreen extends ConsumerStatefulWidget {
  const CreatorStudioScreen({super.key});

  @override
  ConsumerState<CreatorStudioScreen> createState() =>
      _CreatorStudioScreenState();
}

class _CreatorStudioScreenState extends ConsumerState<CreatorStudioScreen> {
  AppStrings get _tr => ref.watch(appStringsProvider);
  int _currentTabIndex = 0;

  // Video Content Tab state
  String _videoFilterStatus = 'ALL';
  final _searchVideoController = TextEditingController();
  String _searchVideoQuery = '';

  // Upload Tab state
  XFile? _selectedVideoFile;
  int? _selectedVideoSizeBytes;
  int? _selectedVideoDurationSec;
  XFile? _selectedThumbnailFile;
  final _uploadTitleController = TextEditingController();
  final _uploadDescController = TextEditingController();
  final _uploadTagInputController = TextEditingController();
  final List<String> _uploadTags = [];
  String _uploadAgeBand = 'PRESCHOOL';
  String _uploadLanguage = 'am';
  String _uploadVideoType = 'LONG_FORM';

  // Profile Tab state
  bool _isEditingProfile = false;
  bool _profileInitialized = false;
  final _displayNameController = TextEditingController();
  final _bioController = TextEditingController();
  final _paymentAccountController = TextEditingController();
  final _paymentPhoneController = TextEditingController();
  final _telebirrNameController = TextEditingController();
  final _cbeNameController = TextEditingController();
  String _paymentPref = 'TELEBIRR';

  final List<String> _suggestedTags = [
    'ተረት',
    'ፊደል',
    'ቁጥር',
    'አኒሜሽን',
    'ባህል',
    'ትምህርት',
    'መዝሙር',
    'ስዕል',
  ];

  bool get _isDark => ref.watch(themeModeProvider) == ThemeMode.dark;
  Color get _darkBg => _isDark ? const Color(0xFF121212) : AppColors.background;
  Color get _cardBg => _isDark ? const Color(0xFF1E1E1E) : AppColors.surface;
  Color get _cardBorder => _isDark ? const Color(0xFF2A2A2A) : AppColors.border;
  Color get _inputBg => _isDark ? const Color(0xFF222222) : const Color(0xFFF7FAF2);
  Color get _borderColor => _isDark ? const Color(0xFF2E2E2E) : AppColors.border;
  Color get _textColor => _isDark ? Colors.white : AppColors.textPrimary;
  Color get _subtextColor => _isDark ? const Color(0xFFB0B0B0) : AppColors.textSecondary;

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(creatorProvider.notifier).loadCreatorData(),
    );
  }

  @override
  void dispose() {
    _searchVideoController.dispose();
    _uploadTitleController.dispose();
    _uploadDescController.dispose();
    _uploadTagInputController.dispose();
    _displayNameController.dispose();
    _bioController.dispose();
    _paymentAccountController.dispose();
    _paymentPhoneController.dispose();
    _telebirrNameController.dispose();
    _cbeNameController.dispose();
    super.dispose();
  }

  void _openStatsScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const CreatorStatsScreen(),
      ),
    );
  }

  void _syncProfileForm(Map<String, dynamic>? profile) {
    if (profile != null && !_profileInitialized) {
      _displayNameController.text = profile['displayName'] as String? ?? '';
      _bioController.text = profile['bio'] as String? ?? '';
      _paymentAccountController.text =
          profile['paymentAccount'] as String? ?? '';
      _paymentPhoneController.text =
          profile['paymentPhone'] as String? ??
          profile['phone'] as String? ??
          '';
      final rawPref = (profile['paymentPref'] as String? ?? 'TELEBIRR').toUpperCase();
      _paymentPref = (rawPref == 'CBE' || rawPref == 'CBE_BIRR') ? 'CBE_BIRR' : 'TELEBIRR';
      final legacyName = profile['paymentName'] as String? ?? '';
      final savedTelebirrName = (profile['telebirrAccountName'] as String? ?? '').trim();
      final savedCbeName = (profile['cbeAccountName'] as String? ?? '').trim();
      _telebirrNameController.text = savedTelebirrName.isNotEmpty
          ? savedTelebirrName
          : (_paymentPref == 'TELEBIRR' ? legacyName : '');
      _cbeNameController.text = savedCbeName.isNotEmpty
          ? savedCbeName
          : (_paymentPref == 'CBE_BIRR' ? legacyName : '');
      _profileInitialized = true;
    }
  }

  void _addTag(String rawTag) {
    final clean = rawTag.trim().replaceAll('#', '');
    if (clean.isNotEmpty && !_uploadTags.contains(clean)) {
      setState(() {
        _uploadTags.add(clean);
        _uploadTagInputController.clear();
      });
    }
  }

  Future<void> _pickVideoFile() async {
    try {
      final picked = await ImagePicker().pickVideo(source: ImageSource.gallery);
      if (picked != null) {
        final length = await picked.length();
        int? detectedDuration;
        try {
          final tempController = VideoPlayerController.file(File(picked.path));
          await tempController.initialize();
          detectedDuration = tempController.value.duration.inSeconds;
          await tempController.dispose();
        } catch (_) {
          // non-blocking if preview engine fails
        }
        setState(() {
          _selectedVideoFile = picked;
          _selectedVideoSizeBytes = length;
          _selectedVideoDurationSec =
              (detectedDuration != null && detectedDuration > 0)
                  ? detectedDuration
                  : null;
        });
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, ApiException.extractMessage(e));
      }
    }
  }

  Future<void> _pickThumbnailFile() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
      );
      if (picked != null) {
        setState(() => _selectedThumbnailFile = picked);
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, ApiException.extractMessage(e));
      }
    }
  }

  Future<void> _startUpload() async {
    /* National ID / verification upload gate commented out — creators verified by default
    final isVerified = ref.read(creatorProvider).isVerified;
    if (!isVerified) {
      ...
      return;
    }
    */

    final title = _uploadTitleController.text.trim();
    if (title.isEmpty) {
      AppToast.showError(context, _tr.get('enter_video_title_error'));
      return;
    }
    if (_selectedVideoFile == null) {
      AppToast.showError(
        context,
        _tr.get('select_video_file_error'),
      );
      return;
    }

    final success = await ref
        .read(creatorProvider.notifier)
        .uploadAndPublishVideo(
          title: title,
          description: _uploadDescController.text.trim(),
          ageBand: _uploadAgeBand,
          language: _uploadLanguage,
          videoType: _uploadVideoType,
          videoFile: File(_selectedVideoFile!.path),
          thumbnailFile: _selectedThumbnailFile != null
              ? File(_selectedThumbnailFile!.path)
              : null,
          customThumbnailUrl: null,
          tags: _uploadTags,
          durationSec: _selectedVideoDurationSec,
        );

    if (success && mounted) {
      AppToast.showSuccess(
        context,
        _tr.get('video_uploaded_review_success'),
      );
      setState(() {
        _selectedVideoFile = null;
        _selectedVideoSizeBytes = null;
        _selectedVideoDurationSec = null;
        _selectedThumbnailFile = null;
        _uploadTitleController.clear();
        _uploadDescController.clear();
        _uploadTags.clear();
        _currentTabIndex = 2; // Jump to videos tab to see the upload
      });
    } else if (!success && mounted) {
      final error = ref.read(creatorProvider).errorMessage ?? _tr.get('upload_failed');
      AppToast.showError(context, _tr.get('upload_failed_with_error', {'error': error}));
    }
  }

  Future<void> _deleteVideo(String videoId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: _cardBorder, width: 1),
        ),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
        actionsPadding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
            ),
            const SizedBox(width: 12),
            Text(
              _tr.get('delete_video'),
              style: GoogleFonts.outfit(color: _textColor, fontWeight: FontWeight.w800, fontSize: 18),
            ),
          ],
        ),
        content: Text(
          _tr.get('delete_video_confirm_desc'),
          style: GoogleFonts.outfit(color: _subtextColor, fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              _tr.get('cancel'),
              style: GoogleFonts.outfit(color: _subtextColor, fontWeight: FontWeight.w700),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_tr.get('delete'), style: GoogleFonts.outfit(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(creatorProvider.notifier).deleteVideo(videoId);
    }
  }

  Future<void> _saveProfile() async {
    final trimmedName = _displayNameController.text.trim();
    if (trimmedName.length < 2) {
      AppToast.showError(context, _tr.get('profile_update_failed'));
      return;
    }

    final telebirrName = _telebirrNameController.text.trim();
    final cbeName = _cbeNameController.text.trim();
    final primaryHolderName = _paymentPref == 'CBE_BIRR'
        ? (cbeName.isNotEmpty ? cbeName : telebirrName)
        : (telebirrName.isNotEmpty ? telebirrName : cbeName);

    final success = await ref
        .read(creatorProvider.notifier)
        .updateProfile(
          displayName: trimmedName,
          bio: _bioController.text.trim(),
          paymentPref: _paymentPref,
          paymentAccount: _paymentAccountController.text.trim(),
          paymentPhone: _paymentPhoneController.text.trim(),
          paymentName: primaryHolderName,
          telebirrAccountName: telebirrName,
          cbeAccountName: cbeName,
        );
    if (!mounted) return;
    if (success) {
      setState(() => _isEditingProfile = false);
      AppToast.showSuccess(
        context,
        _tr.get('profile_updated_success'),
      );
    } else {
      final err = ref.read(creatorProvider).errorMessage;
      AppToast.showError(
        context,
        (err != null && err.isNotEmpty) ? err : _tr.get('profile_update_failed'),
      );
    }
  }

  InputDecoration _inputDecoration(
    String label, {
    IconData? icon,
    String? helperText,
    String? hintText,
  }) => InputDecoration(
    filled: true,
    fillColor: _inputBg,
    labelText: label,
    hintText: hintText,
    hintStyle: TextStyle(
      color: _subtextColor.withValues(alpha: 0.65),
      fontSize: 13,
    ),
    helperText: helperText,
    helperStyle: TextStyle(color: _subtextColor, fontSize: 11),
    labelStyle: TextStyle(color: _subtextColor, fontSize: 13),
    prefixIcon: icon != null
        ? Icon(icon, color: _subtextColor, size: 20)
        : null,
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: _borderColor),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.primary, width: 2),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  );

  @override
  Widget build(BuildContext context) {
    final creatorState = ref.watch(creatorProvider);
    _syncProfileForm(creatorState.profile);

    return Scaffold(
      backgroundColor: _darkBg,
      appBar: AppBar(
        backgroundColor: _isDark ? const Color(0xFF161616) : Colors.white,
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.play_circle_fill_rounded,
                color: Color(0xFF191D17),
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                _tr.get('app_name'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _textColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                _tr.get('kids_badge'),
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const ValueKey('studio_appbar_stats_btn'),
            icon: Icon(
              Icons.bar_chart_rounded,
              color: _isDark ? AppColors.primary : AppColors.primaryDark,
              size: 24,
            ),
            tooltip: _tr.get('channel_stats'),
            onPressed: _openStatsScreen,
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: Icon(
                  Icons.notifications_none_rounded,
                  color: _isDark ? Colors.white70 : AppColors.textPrimary,
                  size: 24,
                ),
                tooltip: _tr.get('notifications'),
                onPressed: () => _showNotificationsSheet(context),
              ),
              if (creatorState.unreadNotificationsCount > 0)
                Positioned(
                  right: 7,
                  top: 7,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      creatorState.unreadNotificationsCount > 9
                          ? '9+'
                          : '${creatorState.unreadNotificationsCount}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          IconButton(
            icon: Icon(
              _isDark
                  ? Icons.light_mode_rounded
                  : Icons.dark_mode_rounded,
              color: _isDark
                  ? AppColors.primary
                  : AppColors.textPrimary,
              size: 22,
            ),
            tooltip: _tr.get('studio_appearance'),
            onPressed: () => ref.read(themeModeProvider.notifier).toggleTheme(),
          ),
          IconButton(
            icon: Icon(
              Icons.refresh_rounded,
              color: _isDark ? Colors.white70 : AppColors.textPrimary,
              size: 22,
            ),
            tooltip: _tr.get('refresh'),
            onPressed: () =>
                ref.read(creatorProvider.notifier).loadCreatorData(),
          ),
        ],
      ),
      body: creatorState.isLoading && creatorState.profile == null
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : IndexedStack(
              index: _currentTabIndex,
              children: [
                _buildUploadTab(creatorState),
                _buildDashboardTab(creatorState),
                _buildVideosTab(creatorState),
                _buildProfileTab(creatorState),
              ],
            ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  Widget _buildBottomNav() => Container(
    decoration: BoxDecoration(
      color: _isDark ? const Color(0xFF161616) : Colors.white,
      border: Border(top: BorderSide(color: _borderColor, width: 0.8)),
    ),
    child: BottomNavigationBar(
      currentIndex: _currentTabIndex,
      type: BottomNavigationBarType.fixed,
      backgroundColor: _isDark ? const Color(0xFF161616) : Colors.white,
      elevation: 0,
      selectedItemColor: AppColors.primaryDark,
      unselectedItemColor: _isDark ? Colors.white38 : AppColors.textSecondary,
      selectedLabelStyle: GoogleFonts.outfit(
        fontWeight: FontWeight.w800,
        fontSize: 11,
      ),
      unselectedLabelStyle: GoogleFonts.outfit(
        fontWeight: FontWeight.w600,
        fontSize: 11,
      ),
      onTap: (i) => setState(() => _currentTabIndex = i),
      items: [
        BottomNavigationBarItem(
          icon: const Icon(Icons.add_circle_outline_rounded),
          activeIcon: const Icon(Icons.add_circle_rounded),
          label: _tr.get('upload_tab'),
        ),
        BottomNavigationBarItem(
          icon: const Icon(Icons.insights_rounded),
          label: _tr.get('dashboard_tab'),
        ),
        BottomNavigationBarItem(
          icon: const Icon(Icons.video_library_outlined),
          activeIcon: const Icon(Icons.video_library_rounded),
          label: _tr.get('videos_tab'),
        ),
        BottomNavigationBarItem(
          icon: const Icon(Icons.account_circle_outlined),
          activeIcon: const Icon(Icons.account_circle_rounded),
          label: _tr.get('profile_tab'),
        ),
      ],
    ),
  );

  // ==================== TAB 0: Ethio Kids ANALYTICS ====================
  Widget _buildDashboardTab(CreatorState state) {
    final profile = state.profile;
    final stats = profile?['stats'] as Map<String, dynamic>?;

    final totalVideos =
        (stats?['totalVideos'] as num?)?.toInt() ?? state.videos.length;
    final published =
        (stats?['publishedVideos'] as num?)?.toInt() ??
        state.videos.where((v) => v.status == 'PUBLISHED').length;
    final totalViews = (stats?['totalViews'] as num?)?.toInt() ?? 0;
    final totalLikes = (stats?['totalLikes'] as num?)?.toInt() ?? 0;
    final totalWatchMinutes =
        (stats?['totalWatchMinutes'] as num?)?.toInt() ?? 0;
    final totalWatchSec =
        (stats?['totalWatchSec'] as num?)?.toInt() ?? (totalWatchMinutes * 60);
    final totalWatchHours =
        (stats?['totalWatchHours'] as num?)?.toDouble() ??
        (totalWatchMinutes / 60.0);
    final monetization = stats?['monetization'] as Map<String, dynamic>?;
    final minWatchHours =
        (monetization?['minWatchHours'] as num?)?.toDouble() ?? 10.0;
    final watchHoursAboveThreshold =
        (monetization?['watchHoursAboveThreshold'] as num?)?.toDouble() ??
        (stats?['watchHoursAboveThreshold'] as num?)?.toDouble() ??
        (totalWatchHours > minWatchHours ? totalWatchHours - minWatchHours : 0.0);
    final meetsWatchHours =
        (monetization?['meetsWatchHours'] as bool?) ??
        (totalWatchHours >= minWatchHours);
    final isMonetized =
        (monetization?['isMonetized'] as bool?) ??
        (state.isVerified && meetsWatchHours);
    final currentBalanceEtb =
        (stats?['currentBalance'] as num?)?.toDouble() ??
        state.balance?.currentBalance ??
        0.0;
    final totalPaidEtb =
        (stats?['totalPaidEtb'] as num?)?.toDouble() ??
        state.balance?.totalWithdrawn ??
        0.0;

    final displayName = profile?['displayName'] as String? ?? _tr.get('creator_studio_role');
    final rawStatus = (profile?['status'] as String?) ?? 'APPROVED';
    final creatorStatus =
        (rawStatus == 'REJECTED' || rawStatus == 'SUSPENDED') ? rawStatus : 'APPROVED';
    final latestVideo = stats?['latestVideo'] as Map<String, dynamic>?;
    final topVideosList =
        (stats?['topVideos'] as List?)?.cast<Map<String, dynamic>>() ?? [];

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => ref.read(creatorProvider.notifier).loadCreatorData(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            /* KYC Identity Verification Alert commented out — verified by default
            if (!state.isVerified) ...[
              _buildVerificationWarningBanner(context, state.verificationStatus),
              const SizedBox(height: 16),
            ],
            */

            // 1. Channel Overview Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _cardBorder),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: AppColors.primary,
                        backgroundImage: profile?['avatarUrl'] != null &&
                                (profile!['avatarUrl'] as String).isNotEmpty
                            ? NetworkImage(_resolveMediaUrl(profile['avatarUrl']))
                            : null,
                        child: profile?['avatarUrl'] == null ||
                                (profile!['avatarUrl'] as String).isEmpty
                            ? Text(
                                displayName.isNotEmpty
                                    ? displayName[0].toUpperCase()
                                    : 'C',
                                style: const TextStyle(
                                  color: Color(0xFF121810),
                                  fontSize: 24,
                                  fontWeight: FontWeight.w900,
                                ),
                              )
                            : null,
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
                                    style: TextStyle(
                                      color: _textColor,
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (state.isVerified) ...[
                                  const SizedBox(width: 6),
                                  const Icon(
                                    Icons.verified,
                                    color: AppColors.primary,
                                    size: 16,
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                _statusBadge(creatorStatus),
                                const SizedBox(width: 8),
                                Text(
                                  _tr.get('published_total_summary', {
                                    'published': '$published',
                                    'total': '$totalVideos',
                                  }),
                                  style: TextStyle(
                                    color: _subtextColor,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const ValueKey('studio_top_stats_btn'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _textColor,
                            side: BorderSide(color: _borderColor),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: _openStatsScreen,
                          icon: Icon(
                            Icons.bar_chart_rounded,
                            size: 16,
                            color: _isDark ? AppColors.primary : AppColors.primaryDark,
                          ),
                          label: Text(
                            _tr.get('channel_stats'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: const Color(0xFF191D17),
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            final channelId = profile?['id'] as String?;
                            if (channelId != null && channelId.isNotEmpty) {
                              context.push('/creator-channel/$channelId');
                            }
                          },
                          icon: const Icon(Icons.open_in_new_rounded, size: 16),
                          label: Text(
                            _tr.get('view_public_channel'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 2. Studio Analytics Overview Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _tr.get('channel_analytics'),
                  style: TextStyle(
                    color: _textColor,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : const Color(0xFFE8ECE2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Text(
                    _tr.get('lifetime_realtime'),
                    style: TextStyle(
                      color: _subtextColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 3. YouTube 4 KPI Grid Cards
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.5,
              children: [
                _ytKpiCard(
                  title: _tr.get('views'),
                  value: _formatCount(totalViews),
                  icon: Icons.visibility_rounded,
                  color: const Color(0xFF4FC3F7),
                  subtitle: _tr.get('total_views'),
                ),
                _ytKpiCard(
                  title: _tr.get('watch_time'),
                  value: totalWatchHours >= 1.0
                      ? '${totalWatchHours.toStringAsFixed(1)}h'
                      : totalWatchMinutes > 0
                      ? '${totalWatchMinutes}m'
                      : '${totalWatchSec}s',
                  icon: Icons.access_time_filled_rounded,
                  color: AppColors.primary,
                  subtitle: _tr.get('watch_hours'),
                ),
                _ytKpiCard(
                  title: _tr.get('subscribers_likes'),
                  value: _formatCount(totalLikes),
                  icon: Icons.favorite_rounded,
                  color: const Color(0xFFFF5252),
                  subtitle: _tr.get('likes'),
                ),
                _ytKpiCard(
                  title: _tr.get('monetization'),
                  value: isMonetized
                      ? _tr.get('verified')
                      : '${totalWatchHours.toStringAsFixed(1)} / ${minWatchHours % 1 == 0 ? minWatchHours.toStringAsFixed(0) : minWatchHours.toStringAsFixed(1)}h',
                  icon: isMonetized
                      ? Icons.verified_rounded
                      : Icons.hourglass_top_rounded,
                  color: isMonetized
                      ? const Color(0xFF00B074)
                      : const Color(0xFFFFB703),
                  subtitle: isMonetized
                      ? _tr.get('ready_for_admin_payouts')
                      : '${minWatchHours % 1 == 0 ? minWatchHours.toStringAsFixed(0) : minWatchHours.toStringAsFixed(1)} ${_tr.get('watch_hours')}',
                ),
              ],
            ),
            const SizedBox(height: 18),

            // 3a. Creator Monetization Eligibility Card
            _buildMonetizationProgressCard(
              currentWatchHours: totalWatchHours,
              minWatchHours: minWatchHours,
              watchHoursAboveThreshold: watchHoursAboveThreshold,
              isKycVerified: state.isVerified,
              meetsWatchHours: meetsWatchHours,
              isMonetized: isMonetized,
              isDark: _isDark,
              cardBg: _cardBg,
              cardBorder: _cardBorder,
              textColor: _textColor,
              subtextColor: _subtextColor,
            ),
            const SizedBox(height: 16),

            // 3b. Creator Admin Payouts & Settlements Card
            _buildFinancialBalanceCard(
              context: context,
              currentBalanceEtb: currentBalanceEtb,
              totalPaidEtb: totalPaidEtb,
              balance: state.balance,
              isMonetized: isMonetized,
              isDark: _isDark,
              cardBg: _cardBg,
              cardBorder: _cardBorder,
              textColor: _textColor,
              subtextColor: _subtextColor,
            ),
            const SizedBox(height: 22),

            // 4. Latest Video Performance (Classic Ethio Kids Card)
            if (latestVideo != null) ...[
              Text(
                _tr.get('latest_video_performance'),
                style: TextStyle(
                  color: _textColor,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: 100,
                            height: 60,
                            color: _isDark ? const Color(0xFF262626) : AppColors.surfaceSubtle,
                            child: Builder(
                              builder: (context) {
                                final vidId = latestVideo['id'] as String? ?? '';
                                final rawThumb = (latestVideo['thumbnailUrl'] as String?)?.isNotEmpty == true
                                    ? latestVideo['thumbnailUrl'] as String
                                    : (vidId.isNotEmpty
                                        ? 'http://${ApiEndpoints.activeHost}/api/v1/videos/$vidId/thumbnail'
                                        : '');
                                return rawThumb.isNotEmpty
                                    ? Image.network(
                                        _resolveMediaUrl(rawThumb),
                                        fit: BoxFit.cover,
                                        errorBuilder: (context, error, stackTrace) => const Icon(
                                          Icons.movie_outlined,
                                          color: AppColors.primary,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.movie_outlined,
                                        color: AppColors.primary,
                                      );
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                latestVideo['title'] as String? ?? _tr.get('untitled_video'),
                                style: TextStyle(
                                  color: _textColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 6),
                              _videoStatusBadge(
                                latestVideo['status'] as String? ?? 'PUBLISHED',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Divider(color: _borderColor, height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _ytMiniMetric(
                          _tr.get('ranking_by_views'),
                          _tr.get('rank_of_total', {'total': '$totalVideos'}),
                          Icons.insights_rounded,
                          AppColors.primary,
                        ),
                        _ytMiniMetric(
                          _tr.get('views'),
                          '${latestVideo['views'] ?? 0}',
                          Icons.visibility_rounded,
                          Colors.lightBlueAccent,
                        ),
                        _ytMiniMetric(
                          _tr.get('likes_label'),
                          '${latestVideo['likes'] ?? 0}',
                          Icons.favorite_rounded,
                          Colors.pinkAccent,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
            ],

            // 5. Top Content / Leaderboard
            if (topVideosList.isNotEmpty) ...[
              Text(
                _tr.get('top_performing_videos'),
                style: TextStyle(
                  color: _textColor,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: topVideosList.length,
                separatorBuilder: (context, index) => const SizedBox(height: 10),
                itemBuilder: (ctx, i) {
                  final v = topVideosList[i];
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _cardBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _cardBorder),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: i == 0
                                ? const Color(0xFFFFD700).withValues(alpha: 0.2)
                                : i == 1
                                ? const Color(0xFFC0C0C0).withValues(alpha: 0.2)
                                : const Color(
                                    0xFFCD7F32,
                                  ).withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              '#${i + 1}',
                              style: TextStyle(
                                color: i == 0
                                    ? const Color(0xFFFFD700)
                                    : i == 1
                                    ? const Color(0xFFE0E0E0)
                                    : const Color(0xFFCD7F32),
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            width: 64,
                            height: 38,
                            color: _isDark ? const Color(0xFF252525) : AppColors.surfaceSubtle,
                            child: Builder(
                              builder: (context) {
                                final vidId = v['id'] as String? ?? '';
                                final rawThumb = (v['thumbnailUrl'] as String?)?.isNotEmpty == true
                                    ? v['thumbnailUrl'] as String
                                    : (vidId.isNotEmpty
                                        ? 'http://${ApiEndpoints.activeHost}/api/v1/videos/$vidId/thumbnail'
                                        : '');
                                return rawThumb.isNotEmpty
                                    ? Image.network(
                                        _resolveMediaUrl(rawThumb),
                                        fit: BoxFit.cover,
                                        errorBuilder: (context, error, stackTrace) => const Icon(
                                          Icons.movie_outlined,
                                          color: AppColors.primary,
                                          size: 18,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.movie_outlined,
                                        color: AppColors.primary,
                                        size: 18,
                                      );
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                v['title'] as String? ?? 'Video',
                                style: TextStyle(
                                  color: _textColor,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Icon(
                                    Icons.visibility_rounded,
                                    size: 12,
                                    color: _subtextColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _formatCount(v['views'] ?? 0),
                                    style: TextStyle(
                                      color: _subtextColor,
                                      fontSize: 11,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  const Icon(
                                    Icons.favorite_rounded,
                                    size: 12,
                                    color: AppColors.accent,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _formatCount(v['likes'] ?? 0),
                                    style: TextStyle(
                                      color: _subtextColor,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
            ],
          ],
        ),
      ),
    );
  }

  Widget _ytKpiCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: _isDark ? 0.2 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: GoogleFonts.outfit(
                  color: _subtextColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 16),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: GoogleFonts.outfit(
                  color: _textColor,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: GoogleFonts.outfit(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _ytMiniMetric(String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.outfit(
            color: _textColor,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: GoogleFonts.outfit(color: _subtextColor, fontSize: 10, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  // ==================== TAB 0: UPLOAD (REAL DEVICE MEDIA) ====================
  Widget _buildUploadTab(CreatorState state) {
    final isUploading = state.isUploading;
    final progress = state.uploadProgress;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.cloud_upload_rounded,
                  color: AppColors.primaryDark,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _tr.get('upload_video'),
                      style: TextStyle(
                        color: _textColor,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      _tr.get('upload_video_subtitle'),
                      style: TextStyle(color: _subtextColor, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // 1. Video Selection Card (Real gallery pick only)
          GestureDetector(
            onTap: isUploading ? null : _pickVideoFile,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _selectedVideoFile != null
                      ? AppColors.primary
                      : _borderColor,
                  width: _selectedVideoFile != null ? 1.8 : 1,
                ),
              ),
              child: _selectedVideoFile == null
                  ? Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: const BoxDecoration(
                            color: AppColors.primaryLight,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.video_file_rounded,
                            color: AppColors.primaryDark,
                            size: 36,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          _tr.get('choose_video_file'),
                          style: TextStyle(
                            color: _textColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _tr.get('select_mp4_mov_hint'),
                          style: TextStyle(color: _subtextColor, fontSize: 12),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: isUploading ? null : _pickVideoFile,
                          icon: const Icon(
                            Icons.folder_open_rounded,
                            size: 18,
                          ),
                          label: Text(_tr.get('browse_gallery')),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: const Color(0xFF191D17),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 22,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.primaryDark,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _selectedVideoFile!.name,
                                style: TextStyle(
                                  color: _textColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _tr.get('ready_to_upload_size', {
                                  'size': ((_selectedVideoSizeBytes ?? 0) / (1024 * 1024)).toStringAsFixed(1),
                                  'dur': _selectedVideoDurationSec != null ? ' • ${_formatDuration(_selectedVideoDurationSec!)}' : '',
                                }),
                                style: const TextStyle(
                                  color: AppColors.primaryDark,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: isUploading
                              ? null
                              : () => setState(() {
                                  _selectedVideoFile = null;
                                  _selectedVideoSizeBytes = null;
                                  _selectedVideoDurationSec = null;
                                }),
                          child: Text(
                            _tr.get('change'),
                            style: const TextStyle(
                              color: AppColors.primaryDark,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 20),

          // 2. Cover / Thumbnail Selection Card
          Text(
            _tr.get('thumbnail_cover'),
            style: TextStyle(
              color: _textColor,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _tr.get('thumbnail_cover_subtitle'),
            style: TextStyle(color: _subtextColor, fontSize: 12),
          ),
          const SizedBox(height: 10),

          GestureDetector(
            onTap: isUploading ? null : _pickThumbnailFile,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                height: 160,
                decoration: BoxDecoration(
                  color: _cardBg,
                  border: Border.all(
                    color: _selectedThumbnailFile != null
                        ? AppColors.primary
                        : _borderColor,
                    width: _selectedThumbnailFile != null ? 1.5 : 1,
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: _selectedThumbnailFile != null
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.file(
                            File(_selectedThumbnailFile!.path),
                            fit: BoxFit.cover,
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: GestureDetector(
                              onTap: () =>
                                  setState(() => _selectedThumbnailFile = null),
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.75),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  color: Colors.white,
                                  size: 16,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 8,
                            left: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.75),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    color: AppColors.primary,
                                    size: 14,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    _tr.get('cover_selected'),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: const BoxDecoration(
                              color: AppColors.primaryLight,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.add_photo_alternate_rounded,
                              color: AppColors.primaryDark,
                              size: 28,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _tr.get('select_thumbnail_photo'),
                            style: TextStyle(
                              color: _textColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _tr.get('aspect_ratio_16_9_hint'),
                            style: TextStyle(
                              color: _subtextColor,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // 3. Metadata Inputs
          TextField(
            controller: _uploadTitleController,
            cursorColor: AppColors.primary,
            style: TextStyle(color: _textColor, fontSize: 14),
            decoration: _inputDecoration(
              _tr.get('video_title_required_label'),
              hintText: _tr.get('video_title_example_hint'),
              icon: Icons.title_rounded,
            ),
          ),
          const SizedBox(height: 14),

          TextField(
            controller: _uploadDescController,
            maxLines: 3,
            cursorColor: AppColors.primary,
            style: TextStyle(color: _textColor, fontSize: 13),
            decoration: _inputDecoration(
              _tr.get('description_optional_label'),
              hintText: _tr.get('video_desc_example_hint'),
              icon: Icons.notes_rounded,
            ),
          ),
          const SizedBox(height: 16),

          // 4. Age Band & Language Selectors
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _uploadAgeBand,
                  dropdownColor: _cardBg,
                  style: TextStyle(color: _textColor, fontSize: 13),
                  decoration: _inputDecoration(_tr.get('age_band')),
                  items: AppConstants.ageBands
                      .map(
                        (b) => DropdownMenuItem(
                          value: b,
                          child: Text(
                            _tr.getAgeBandDisplay(b),
                            style: TextStyle(color: _textColor),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _uploadAgeBand = v);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _uploadLanguage,
                  dropdownColor: _cardBg,
                  style: TextStyle(color: _textColor, fontSize: 13),
                  decoration: _inputDecoration(_tr.get('language')),
                  items: [
                    DropdownMenuItem(
                      value: 'am',
                      child: Text(_tr.get('switch_to_amharic'), style: TextStyle(color: _textColor)),
                    ),
                    DropdownMenuItem(
                      value: 'om',
                      child: Text(_tr.get('afaan_oromoo'), style: TextStyle(color: _textColor)),
                    ),
                    DropdownMenuItem(
                      value: 'ti',
                      child: Text(_tr.get('tigrigna'), style: TextStyle(color: _textColor)),
                    ),
                    DropdownMenuItem(
                      value: 'en',
                      child: Text(_tr.get('switch_to_english'), style: TextStyle(color: _textColor)),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _uploadLanguage = v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 5. Video Format selector
          DropdownButtonFormField<String>(
            initialValue: _uploadVideoType,
            dropdownColor: _cardBg,
            style: TextStyle(color: _textColor, fontSize: 13),
            decoration: _inputDecoration(_tr.get('content_format')),
            items: [
              DropdownMenuItem(
                value: 'LONG_FORM',
                child: Text(
                  _tr.get('standard_episode_format'),
                  style: TextStyle(color: _textColor),
                ),
              ),
              DropdownMenuItem(
                value: 'SHORT_FORM',
                child: Text(
                  _tr.get('shorts_clip_format'),
                  style: TextStyle(color: _textColor),
                ),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _uploadVideoType = v);
            },
          ),
          const SizedBox(height: 20),

          // 6. Tags
          Text(
            _tr.get('tags_and_categories'),
            style: TextStyle(
              color: _textColor,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 8),
          if (_uploadTags.isNotEmpty) ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _uploadTags
                  .map(
                    (tag) => Chip(
                      backgroundColor: AppColors.primaryLight,
                      side: const BorderSide(color: AppColors.primary),
                      label: Text(
                        '#$tag',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                      deleteIcon: const Icon(
                        Icons.close_rounded,
                        size: 14,
                        color: AppColors.textPrimary,
                      ),
                      onDeleted: () => setState(() => _uploadTags.remove(tag)),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _uploadTagInputController,
                  cursorColor: AppColors.primary,
                  style: TextStyle(color: _textColor, fontSize: 13),
                  decoration: _inputDecoration(_tr.get('add_tag_hint')),
                  onSubmitted: _addTag,
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: const Color(0xFF191D17),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                ),
                onPressed: () => _addTag(_uploadTagInputController.text),
                child: Text(
                  _tr.get('add_short_btn'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: _suggestedTags.map((tag) {
              final added = _uploadTags.contains(tag);
              return GestureDetector(
                onTap: () {
                  if (!added) _addTag(tag);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: added
                        ? AppColors.primaryLight
                        : (_isDark ? const Color(0xFF222222) : Colors.white),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: added
                          ? AppColors.primary
                          : _borderColor,
                    ),
                  ),
                  child: Text(
                    '+ $tag',
                    style: TextStyle(
                      color: added ? AppColors.primaryDark : _subtextColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 24),

          // 7. Progress & Submit Button
          if (isUploading) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _tr.get('uploading_to_studio'),
                  style: TextStyle(color: _textColor, fontSize: 12),
                ),
                Text(
                  '${(progress * 100).toInt()}%',
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                backgroundColor: _isDark ? Colors.white12 : AppColors.surfaceSubtle,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppColors.primary,
                ),
                minHeight: 6,
              ),
            ),
            const SizedBox(height: 20),
          ],

          KidButton(
            label: isUploading ? 'Uploading Video...' : ref.watch(appStringsProvider).get('publish_video'),
            backgroundColor: AppColors.primary,
            textColor: const Color(0xFF191D17),
            isLoading: isUploading,
            onPressed: isUploading ? null : _startUpload,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // ==================== TAB 2: Ethio Kids CONTENT / VIDEOS ====================
  Widget _buildVideosTab(CreatorState state) {
    // Filter videos based on status and search query
    final filteredVideos = state.videos.where((v) {
      if (_videoFilterStatus == 'PUBLISHED' && v.status != 'PUBLISHED') {
        return false;
      }
      if (_videoFilterStatus == 'PENDING_REVIEW' &&
          v.status != 'PENDING_REVIEW' &&
          v.status != 'UNDER_REVIEW') {
        return false;
      }
      if (_videoFilterStatus == 'DRAFT' &&
          v.status != 'DRAFT' &&
          v.status != 'UPLOADING' &&
          v.status != 'UPLOADED') {
        return false;
      }
      if (_searchVideoQuery.isNotEmpty) {
        final q = _searchVideoQuery.toLowerCase();
        final matchTitle = v.title.toLowerCase().contains(q);
        final matchTag = v.tags.any((t) => t.toLowerCase().contains(q));
        if (!matchTitle && !matchTag) return false;
      }
      return true;
    }).toList();

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => ref.read(creatorProvider.notifier).loadCreatorData(),
      child: Column(
        children: [
          // 1. Search Bar & Filter Header
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: _cardBg,
              border: Border(bottom: BorderSide(color: _borderColor, width: 0.8)),
            ),
            child: Column(
              children: [
                TextField(
                  controller: _searchVideoController,
                  cursorColor: AppColors.primary,
                  style: TextStyle(color: _textColor, fontSize: 13),
                  onChanged: (val) =>
                      setState(() => _searchVideoQuery = val.trim()),
                  decoration: InputDecoration(
                    hintText: _tr.get('search_studio_videos_hint'),
                    hintStyle: TextStyle(
                      color: _subtextColor,
                      fontSize: 13,
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: _subtextColor,
                      size: 20,
                    ),
                    suffixIcon: _searchVideoQuery.isNotEmpty
                        ? GestureDetector(
                            onTap: () {
                              _searchVideoController.clear();
                              setState(() => _searchVideoQuery = '');
                            },
                            child: Icon(
                              Icons.close_rounded,
                              color: _subtextColor,
                              size: 18,
                            ),
                          )
                        : null,
                    filled: true,
                    fillColor: _inputBg,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: _borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: _borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Filter chips: All, Published, In Review, Drafts
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _filterChip(_tr.get('all'), 'ALL', state.videos.length),
                      const SizedBox(width: 8),
                      _filterChip(
                        _tr.get('published_label'),
                        'PUBLISHED',
                        state.videos
                            .where((v) => v.status == 'PUBLISHED')
                            .length,
                      ),
                      const SizedBox(width: 8),
                      _filterChip(
                        _tr.get('in_review'),
                        'PENDING_REVIEW',
                        state.videos
                            .where(
                              (v) =>
                                  v.status == 'PENDING_REVIEW' ||
                                  v.status == 'UNDER_REVIEW',
                            )
                            .length,
                      ),
                      const SizedBox(width: 8),
                      _filterChip(
                        _tr.get('drafts_label'),
                        'DRAFT',
                        state.videos
                            .where(
                              (v) =>
                                  v.status == 'DRAFT' ||
                                  v.status == 'UPLOADING' ||
                                  v.status == 'UPLOADED',
                            )
                            .length,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 2. Videos List
          Expanded(
            child: filteredVideos.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: const BoxDecoration(
                            color: AppColors.primaryLight,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.video_library_outlined,
                            color: AppColors.primaryDark,
                            size: 42,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          _searchVideoQuery.isNotEmpty
                              ? _tr.get('no_videos_match_query', {'query': _searchVideoQuery})
                              : _tr.get('no_videos_in_filter'),
                          style: TextStyle(
                            color: _textColor,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _tr.get('upload_new_video_prompt'),
                          style: TextStyle(color: _subtextColor, fontSize: 13),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: () => setState(() => _currentTabIndex = 0),
                          icon: const Icon(
                            Icons.cloud_upload_rounded,
                            size: 16,
                          ),
                          label: Text(_tr.get('upload_video')),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: const Color(0xFF191D17),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    itemCount: filteredVideos.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final video = filteredVideos[index];
                      return _ytVideoListItem(video);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, String value, int count) {
    final selected = _videoFilterStatus == value;
    return GestureDetector(
      onTap: () => setState(() => _videoFilterStatus = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary
              : (_isDark ? const Color(0xFF222222) : AppColors.surface),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primary : _borderColor,
          ),
        ),
        child: Text(
          '$label ($count)',
          style: TextStyle(
            color: selected ? const Color(0xFF191D17) : _subtextColor,
            fontSize: 12,
            fontWeight: selected ? FontWeight.bold : FontWeight.w600,
          ),
        ),
      ),
    );
  }

  // Ethio Kids Mobile Video Card Item
  Widget _ytVideoListItem(CreatorVideoModel video) {
    final thumb = _resolveMediaUrl(
      video.thumbnailUrl?.isNotEmpty == true
          ? video.thumbnailUrl!
          : 'http://${ApiEndpoints.activeHost}/api/v1/videos/${video.id}/thumbnail',
    );
    final profile = ref.read(creatorProvider).profile;

    return InkWell(
      onTap: () {
        context.push(
          '/video-player',
          extra: {
            'videoId': video.id,
            'title': video.title,
            'creatorId': profile?['id'],
            'playbackUrl':
                'http://${ApiEndpoints.activeHost}/api/v1/videos/${video.id}/stream',
            'channelName': profile?['displayName'] ?? _tr.get('my_studio'),
            'channelAvatar': profile?['avatarUrl'],
            'description': video.description ?? '',
            'tags': video.tags,
            'ageBand': video.ageBand,
            'isCreator': true,
            'status': video.status,
            'videoType': video.videoType,
            'language': video.language,
            'durationSeconds': video.durationSeconds,
            'createdAt': video.createdAt.toIso8601String(),
            'views': '${video.viewsCount}',
            'likes': video.likesCount,
          },
        );
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _cardBorder),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 16:9 Thumbnail with Duration & Status
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 116,
                height: 68,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    thumb.isNotEmpty
                        ? Image.network(
                            thumb,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => Container(
                              color: _isDark ? const Color(0xFF262626) : AppColors.surfaceSubtle,
                              child: const Icon(
                                Icons.movie_outlined,
                                color: AppColors.primary,
                                size: 28,
                              ),
                            ),
                          )
                        : Container(
                            color: _isDark ? const Color(0xFF262626) : AppColors.surfaceSubtle,
                            child: const Icon(
                              Icons.movie_outlined,
                              color: AppColors.primary,
                              size: 28,
                            ),
                          ),
                    // Duration badge
                    if (video.durationSeconds > 0)
                      Positioned(
                        bottom: 4,
                        right: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            _formatDuration(video.durationSeconds),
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
            ),
            const SizedBox(width: 12),

            // Video Details (Title, Status, Stats)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    video.title,
                    style: TextStyle(
                      color: _textColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      height: 1.3,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      _videoStatusBadge(video.status),
                      const SizedBox(width: 6),
                      Text(
                        _formatDate(video.createdAt),
                        style: TextStyle(
                          color: _subtextColor,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _videoStat(
                        Icons.visibility_rounded,
                        _formatCount(video.viewsCount),
                      ),
                      const SizedBox(width: 12),
                      _videoStat(
                        Icons.favorite_rounded,
                        _formatCount(video.likesCount),
                      ),
                      const Spacer(),
                      AgeBandBadge(ageBand: video.ageBand),
                    ],
                  ),
                ],
              ),
            ),

            // 3-dots Menu
            IconButton(
              icon: Icon(
                Icons.more_vert_rounded,
                color: _subtextColor,
                size: 20,
              ),
              onPressed: () => _showVideoActionSheet(video),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ],
        ),
      ),
    );
  }

  void _showVideoActionSheet(CreatorVideoModel video) {
    showModalBottomSheet(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(
                  Icons.play_circle_fill_rounded,
                  color: AppColors.primary,
                  size: 24,
                ),
                title: Text(
                  _tr.get('play_preview'),
                  style: TextStyle(
                    color: _textColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  context.push(
                    '/video-player',
                    extra: {
                      'videoId': video.id,
                      'title': video.title,
                      'playbackUrl':
                          'http://${ApiEndpoints.activeHost}/api/v1/videos/${video.id}/stream',
                      'channelName': _tr.get('my_studio'),
                      'description': video.description ?? '',
                      'tags': video.tags,
                      'ageBand': video.ageBand,
                      'isCreator': true,
                      'status': video.status,
                      'videoType': video.videoType,
                      'language': video.language,
                      'durationSeconds': video.durationSeconds,
                      'createdAt': video.createdAt.toIso8601String(),
                      'views': '${video.viewsCount}',
                      'likes': video.likesCount,
                    },
                  );
                },
              ),
              if (video.status != 'PUBLISHED')
                ListTile(
                  leading: const Icon(
                    Icons.delete_forever_rounded,
                    color: Colors.redAccent,
                    size: 24,
                  ),
                  title: Text(
                    _tr.get('delete_video'),
                    style: const TextStyle(
                      color: Colors.redAccent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _deleteVideo(video.id);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _videoStat(IconData icon, String value) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: _subtextColor, size: 12),
      const SizedBox(width: 3),
      Text(value, style: TextStyle(color: _subtextColor, fontSize: 11)),
    ],
  );

  Widget _videoStatusBadge(String status) {
    Color bg;
    Color fg;
    String label;
    IconData icon;
    switch (status) {
      case 'PUBLISHED':
        bg = _isDark ? Colors.green.withValues(alpha: 0.2) : const Color(0xFFE8F5E9);
        fg = _isDark ? Colors.greenAccent : const Color(0xFF2E7D32);
        label = _tr.get('public_label');
        icon = Icons.public_rounded;
        break;
      case 'PENDING_REVIEW':
        bg = _isDark ? Colors.amber.withValues(alpha: 0.2) : const Color(0xFFFFF8E1);
        fg = _isDark ? Colors.amberAccent : const Color(0xFFF57F17);
        label = _tr.get('in_review');
        icon = Icons.hourglass_top_rounded;
        break;
      case 'UNDER_REVIEW':
        bg = _isDark ? Colors.orange.withValues(alpha: 0.2) : const Color(0xFFFFF3E0);
        fg = _isDark ? Colors.orangeAccent : const Color(0xFFE65100);
        label = _tr.get('reviewing_status');
        icon = Icons.rate_review_rounded;
        break;
      case 'REJECTED':
        bg = _isDark ? Colors.red.withValues(alpha: 0.2) : const Color(0xFFFFEBEE);
        fg = _isDark ? Colors.redAccent : const Color(0xFFC62828);
        label = _tr.get('rejected');
        icon = Icons.cancel_rounded;
        break;
      case 'UPLOADING':
        bg = _isDark ? Colors.blue.withValues(alpha: 0.2) : const Color(0xFFE3F2FD);
        fg = _isDark ? Colors.lightBlueAccent : const Color(0xFF1565C0);
        label = _tr.get('uploading_status');
        icon = Icons.cloud_upload_rounded;
        break;
      case 'UPLOADED':
        bg = _isDark ? Colors.blueAccent.withValues(alpha: 0.2) : const Color(0xFFE8EAF6);
        fg = _isDark ? Colors.lightBlueAccent : const Color(0xFF283593);
        label = _tr.get('processing_status');
        icon = Icons.cloud_done_rounded;
        break;
      default:
        bg = _isDark ? Colors.white10 : AppColors.surfaceSubtle;
        fg = _subtextColor;
        label = status;
        icon = Icons.info_outline_rounded;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: fg, size: 10),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // ==================== TAB 3: PROFILE & PAYOUT SETTINGS (REVAMPED) ====================
  Widget _buildProfileTab(CreatorState state) {
    final profile = state.profile;
    final displayName = profile?['displayName'] as String? ?? '';
    final bio = profile?['bio'] as String? ?? '';
    final rawStatus = (profile?['status'] as String?) ?? 'APPROVED';
    final creatorStatus =
        (rawStatus == 'REJECTED' || rawStatus == 'SUSPENDED') ? rawStatus : 'APPROVED';
    final avatarUrl = profile?['avatarUrl'] as String?;
    final bannerUrl = profile?['bannerUrl'] as String?;

    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final dividerColor = isDark ? const Color(0xFF2E2E2E) : AppColors.border;
    final iconBgColor = isDark ? const Color(0xFF262626) : AppColors.surfaceSubtle;
    final iconColor = isDark ? AppColors.primary : AppColors.primaryDark;
    final chevronColor = isDark ? const Color(0xFF6B7280) : AppColors.textSecondary.withValues(alpha: 0.6);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Channel Profile Hero Header
          Container(
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _cardBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.03),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                // Cover Banner
                SizedBox(
                  height: 135,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      bannerUrl != null && bannerUrl.isNotEmpty
                          ? Image.network(
                              ApiEndpoints.resolveMediaUrl(bannerUrl),
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  _defaultBannerBox(),
                            )
                          : _defaultBannerBox(),
                      // Edit Banner Button
                      Positioned(
                        top: 10,
                        right: 10,
                        child: GestureDetector(
                          onTap: _pickAndUploadBanner,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.camera_alt_rounded,
                                    size: 13, color: Colors.white),
                                const SizedBox(width: 5),
                                Text(
                                  _tr.get('banner_label'),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Overlapping Avatar & Identity
                Transform.translate(
                  offset: const Offset(0, -32),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: _cardBg, width: 3.5),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: CircleAvatar(
                                radius: 40,
                                backgroundColor: isDark ? AppColors.primaryDarkContainer : AppColors.primaryLight,
                                backgroundImage: avatarUrl != null &&
                                        avatarUrl.isNotEmpty
                                    ? NetworkImage(
                                        ApiEndpoints.resolveMediaUrl(avatarUrl))
                                    : null,
                                child: avatarUrl == null || avatarUrl.isEmpty
                                    ? Text(
                                        displayName.isNotEmpty
                                            ? displayName[0].toUpperCase()
                                            : 'C',
                                        style: TextStyle(
                                          color: isDark ? AppColors.primary : AppColors.primaryDark,
                                          fontSize: 32,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: GestureDetector(
                                onTap: _pickAndUploadAvatar,
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: _cardBg, width: 2),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.15),
                                        blurRadius: 4,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.camera_alt_rounded,
                                    size: 13,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                displayName.isNotEmpty
                                    ? displayName
                                    : _tr.get('creator_studio_role'),
                                style: TextStyle(
                                  color: _textColor,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (state.isVerified) ...[
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.verified_rounded,
                                color: AppColors.primaryDark,
                                size: 18,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '@${displayName.toLowerCase().replaceAll(' ', '')}',
                          style: TextStyle(
                            color: _subtextColor,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _statusBadge(creatorStatus),
                        if (bio.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            bio,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _textColor.withValues(alpha: 0.85),
                              fontSize: 13,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // View Public Channel Action Button
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: const Color(0xFF191D17),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              elevation: 0,
            ),
            onPressed: () {
              final channelId = profile?['id'] as String?;
              if (channelId != null && channelId.isNotEmpty) {
                context.push('/creator-channel/$channelId');
              }
            },
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            label: Text(
              _tr.get('view_channel_as_public'),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(height: 14),

          /* Identity Verification KYC card commented out (creators verified by default)
          _buildVerificationSettingRow(
            context: context,
            status: state.verificationStatus,
            isDark: isDark,
            cardBg: _cardBg,
            cardBorder: _cardBorder,
            textColor: _textColor,
            subtextColor: _subtextColor,
          ),
          const SizedBox(height: 12),
          */

          // Financial Ledger & Payouts Card
          _buildPayoutSettingRow(
            context: context,
            profile: profile,
            balance: state.balance,
            isDark: isDark,
            cardBg: _cardBg,
            cardBorder: _cardBorder,
            textColor: _textColor,
            subtextColor: _subtextColor,
          ),
          const SizedBox(height: 20),

          if (!_isEditingProfile) ...[
            // ================= VIEW MODE =================
            // 2. Section 1: Studio Controls & Settings (Action Card matching Parent)
            _buildSectionHeader(_tr.get('studio_controls_settings'), _textColor),
            Container(
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: dividerColor),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.03),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                children: [
                  // Item 1: Account Info (collects all creator account & payout details in one view)
                  _buildProfileMenuItem(
                    key: const ValueKey('creator_account_info_item'),
                    icon: Icons.account_circle_outlined,
                    title: _tr.get('account_info'),
                    iconBgColor: iconBgColor,
                    iconColor: iconColor,
                    textColor: _textColor,
                    chevronColor: chevronColor,
                    onTap: () => _showCreatorAccountInfoSheet(context, state),
                  ),
                  Divider(height: 1, thickness: 1, color: dividerColor),

                  // Item 2: Edit Profile & Payout Details
                  _buildProfileMenuItem(
                    icon: Icons.edit_note_rounded,
                    title: _tr.get('edit_profile_payment'),
                    iconBgColor: iconBgColor,
                    iconColor: iconColor,
                    textColor: _textColor,
                    chevronColor: chevronColor,
                    onTap: () => setState(() => _isEditingProfile = true),
                  ),
                  Divider(height: 1, thickness: 1, color: dividerColor),

                  // Item 3: Language Selector Popup
                  _buildProfileMenuItem(
                    icon: Icons.language_rounded,
                    title: _tr.get('language'),
                    trailingBadge: _tr.get('current_language_label'),
                    iconBgColor: iconBgColor,
                    iconColor: iconColor,
                    textColor: _textColor,
                    chevronColor: chevronColor,
                    onTap: () => _showLanguageSelectorPopup(context),
                  ),
                  Divider(height: 1, thickness: 1, color: dividerColor),

                  // Item 4: Studio Appearance (Dark Mode)
                  _buildProfileMenuItem(
                    icon: isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                    title: _tr.get('studio_appearance'),
                    trailingWidget: Switch(
                      value: isDark,
                      activeThumbColor: AppColors.primary,
                      onChanged: (val) {
                        ref.read(themeModeProvider.notifier).setThemeMode(
                              val ? ThemeMode.dark : ThemeMode.light,
                            );
                      },
                    ),
                    iconBgColor: iconBgColor,
                    iconColor: iconColor,
                    textColor: _textColor,
                    chevronColor: chevronColor,
                    onTap: () => ref.read(themeModeProvider.notifier).toggleTheme(),
                  ),
                  Divider(height: 1, thickness: 1, color: dividerColor),

                  // Item 5: Log Out (Red Styled Row)
                  _buildProfileMenuItem(
                    icon: Icons.power_settings_new_rounded,
                    title: _tr.get('log_out'),
                    iconBgColor: isDark ? const Color(0xFF381A1A) : AppColors.accent.withValues(alpha: 0.12),
                    iconColor: AppColors.accent,
                    textColor: AppColors.accent,
                    chevronColor: AppColors.accent.withValues(alpha: 0.5),
                    onTap: () async {
                      final router = GoRouter.of(context);
                      await ref.read(authProvider.notifier).logout();
                      router.go('/login');
                    },
                  ),
                ],
              ),
            ),
          ] else ...[
            // ================= EDIT MODE =================
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.5),
                  width: 1.5,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.edit_rounded,
                          color: AppColors.primaryDark,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _tr.get('edit_profile_payment'),
                        style: TextStyle(
                          color: _textColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () =>
                            setState(() => _isEditingProfile = false),
                        child: Text(
                          _tr.get('cancel'),
                          style: TextStyle(
                            color: _subtextColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  TextField(
                    controller: _displayNameController,
                    cursorColor: AppColors.primary,
                    style: TextStyle(color: _textColor, fontSize: 14),
                    decoration: _inputDecoration(
                      _tr.get('channel_name'),
                      hintText: _tr.get('studio_or_channel_name'),
                      icon: Icons.movie_filter_rounded,
                    ),
                  ),
                  const SizedBox(height: 12),

                  TextField(
                    controller: _bioController,
                    maxLines: 2,
                    cursorColor: AppColors.primary,
                    style: TextStyle(color: _textColor, fontSize: 13),
                    decoration: _inputDecoration(
                      _tr.get('bio_label'),
                      hintText: _tr.get('creator_bio_desc'),
                      icon: Icons.info_outline_rounded,
                    ),
                  ),
                  const SizedBox(height: 18),

                  Text(
                    _tr.get('payout_configuration'),
                    style: TextStyle(
                      color: _textColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 10),

                  CreatorPayoutFields(
                    tr: _tr,
                    selectedMethod: _paymentPref,
                    onMethodChanged: (v) => setState(() => _paymentPref = v),
                    telebirrController: _paymentPhoneController,
                    telebirrHolderController: _telebirrNameController,
                    cbeController: _paymentAccountController,
                    cbeHolderController: _cbeNameController,
                    isDark: isDark,
                    cardBg: _cardBg,
                    inputFill: _inputBg,
                    borderColor: _borderColor,
                    textColor: _textColor,
                    subtextColor: _subtextColor,
                  ),
                  const SizedBox(height: 18),

                  ElevatedButton(
                    onPressed: state.isLoading ? null : _saveProfile,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: const Color(0xFF191D17),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: state.isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF191D17),
                            ),
                          )
                        : Text(
                            _tr.get('save_changes'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 28),
        ],
      ),
    );
  }

  // --- Section Header Widget ---
  Widget _buildSectionHeader(String title, Color textColor) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: 6, bottom: 8),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: textColor,
            letterSpacing: -0.2,
          ),
        ),
      ),
    );
  }

  // --- Reusable Menu Item (Action Row) ---
  Widget _buildProfileMenuItem({
    Key? key,
    required IconData icon,
    required String title,
    String? trailingBadge,
    Widget? trailingWidget,
    required Color iconBgColor,
    required Color iconColor,
    required Color textColor,
    required Color chevronColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: iconBgColor,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: iconColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                  letterSpacing: -0.2,
                ),
              ),
            ),
            if (trailingBadge != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  color: iconBgColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  trailingBadge,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: iconColor,
                  ),
                ),
              ),
            ],
            if (trailingWidget != null) ...[
              trailingWidget,
            ] else ...[
              Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: chevronColor,
              ),
            ],
          ],
        ),
      ),
    );
  }

  // --- Reusable Info-Only Row ---
  Widget _buildProfileInfoItem({
    required IconData icon,
    required String title,
    String? value,
    Widget? trailingWidget,
    required Color iconBgColor,
    required Color iconColor,
    required Color textColor,
    required Color subtextColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconBgColor,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: iconColor,
              size: 19,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: textColor,
                letterSpacing: -0.2,
              ),
            ),
          ),
          if (trailingWidget != null) ...[
            trailingWidget,
          ] else if (value != null) ...[
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: subtextColor,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // --- Language Selector Popup (Dialog Popup Centered on Screen) ---
  void _showLanguageSelectorPopup(BuildContext context) {
    final tr = ref.read(appStringsProvider);
    final currentLang = ref.read(appLanguageProvider);
    final isDark = ref.read(themeModeProvider) == ThemeMode.dark;
    final dialogBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor = isDark ? const Color(0xFFB0B0B0) : AppColors.textSecondary;
    final borderColor = isDark ? const Color(0xFF2E2E2E) : AppColors.border;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: dialogBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 6),
        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        actionsPadding: const EdgeInsets.fromLTRB(24, 4, 24, 18),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isDark ? AppColors.primaryDarkContainer : AppColors.primaryLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.language_rounded,
                color: AppColors.primaryDark,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr.get('choose_language'),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tr.get('select_language_desc'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: subtextColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),

            // English Option
            _buildLanguageOptionTile(
              title: _tr.get('switch_to_english'),
              subtitle: _tr.get('switch_to_english'),
              badgeText: 'EN',
              isSelected: currentLang == 'en',
              isDark: isDark,
              textColor: textColor,
              borderColor: borderColor,
              onTap: () {
                ref.read(appLanguageProvider.notifier).setLanguage('en');
                Navigator.pop(ctx);
              },
            ),
            const SizedBox(height: 12),

            // Amharic Option
            _buildLanguageOptionTile(
              title: _tr.get('switch_to_amharic'),
              subtitle: _tr.get('amharic'),
              badgeText: 'አማ',
              isSelected: currentLang == 'am',
              isDark: isDark,
              textColor: textColor,
              borderColor: borderColor,
              onTap: () {
                ref.read(appLanguageProvider.notifier).setLanguage('am');
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: TextButton.styleFrom(
              foregroundColor: subtextColor,
              textStyle: const TextStyle(fontWeight: FontWeight.w700),
            ),
            child: Text(tr.get('cancel')),
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageOptionTile({
    required String title,
    required String subtitle,
    required String badgeText,
    required bool isSelected,
    required bool isDark,
    required Color textColor,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    final subtextColor = isDark ? const Color(0xFFB0B0B0) : AppColors.textSecondary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? AppColors.primaryDarkContainer : AppColors.primaryLight)
              : (isDark ? const Color(0xFF262626) : AppColors.surfaceSubtle),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.primaryDark : borderColor,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primary.withValues(alpha: 0.35)
                    : (isDark ? const Color(0xFF333333) : Colors.white),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: isSelected
                        ? AppColors.primaryDark
                        : (isDark ? Colors.white70 : AppColors.textSecondary),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: subtextColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              isSelected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: isSelected ? AppColors.primaryDark : (isDark ? Colors.grey[600] : AppColors.border),
              size: 22,
            ),
          ],
        ),
      ),
    );
  }

  // Account Info Detail Sheet (every detail of the creator account in one view, matching Parent)
  void _showCreatorAccountInfoSheet(BuildContext context, CreatorState state) {
    final tr = ref.read(appStringsProvider);
    final authState = ref.read(authProvider);
    final user = authState.user;
    final profile = state.profile;

    final isDark = ref.read(themeModeProvider) == ThemeMode.dark;
    final sheetBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final dividerColor = isDark ? const Color(0xFF2E2E2E) : AppColors.border;
    final iconBgColor = isDark ? const Color(0xFF262626) : AppColors.surfaceSubtle;
    final iconColor = isDark ? AppColors.primary : AppColors.primaryDark;

    final displayName = (profile?['displayName'] as String? ?? '').trim();
    final fullName = (user?.fullName != null && user!.fullName!.trim().isNotEmpty)
        ? user.fullName!.trim()
        : (displayName.isNotEmpty ? displayName : tr.get('creator_studio_role'));
    final bio = (profile?['bio'] as String? ?? '').trim();
    final email = (profile?['email'] as String? ?? user?.email ?? '').trim();
    final phone = (profile?['phone'] as String? ?? user?.phone ?? '').trim();
    final country = (profile?['country'] as String? ?? 'ET').trim();
    final rawStatus = (profile?['status'] as String?) ?? 'APPROVED';
    final creatorStatus =
        (rawStatus == 'REJECTED' || rawStatus == 'SUSPENDED') ? rawStatus : 'APPROVED';
    final paymentPref = (profile?['paymentPref'] as String? ?? 'TELEBIRR').trim();
    final isCbePrimary = paymentPref.toUpperCase().contains('CBE');
    final paymentAccount = (profile?['paymentAccount'] as String? ?? '').trim();
    final paymentPhone = (profile?['paymentPhone'] as String? ?? phone).trim();
    final legacyPaymentName = (profile?['paymentName'] as String? ?? '').trim();
    final telebirrHolder = (profile?['telebirrAccountName'] as String? ?? '').trim().isNotEmpty
        ? (profile?['telebirrAccountName'] as String).trim()
        : (!isCbePrimary ? legacyPaymentName : '');
    final cbeHolder = (profile?['cbeAccountName'] as String? ?? '').trim().isNotEmpty
        ? (profile?['cbeAccountName'] as String).trim()
        : (isCbePrimary ? legacyPaymentName : '');
    final createdAt = profile?['createdAt'] as String?;
    final handle = displayName.isNotEmpty
        ? '@${displayName.toLowerCase().replaceAll(' ', '')}'
        : tr.get('not_provided');

    final stats = profile?['stats'] as Map<String, dynamic>?;
    final balanceEtb = state.balance?.currentBalance ??
        (stats?['currentBalance'] as num?)?.toDouble() ??
        0.0;
    final paidEtb = state.balance?.totalWithdrawn ??
        (stats?['totalPaidEtb'] as num?)?.toDouble() ??
        0.0;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.92,
        expand: false,
        builder: (_, scrollController) => SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 16, 12),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.account_circle_outlined,
                        color: AppColors.primaryDark,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        tr.get('account_info'),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _textColor,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: _textColor),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: dividerColor),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  children: [
                    _buildProfileInfoItem(
                      icon: Icons.storefront_rounded,
                      title: tr.get('channel_name'),
                      value: displayName.isNotEmpty ? displayName : tr.get('not_provided'),
                      iconBgColor: iconBgColor,
                      iconColor: iconColor,
                      textColor: _textColor,
                      subtextColor: _subtextColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildProfileInfoItem(
                      icon: Icons.alternate_email_rounded,
                      title: tr.get('channel_handle'),
                      value: handle,
                      iconBgColor: iconBgColor,
                      iconColor: iconColor,
                      textColor: _textColor,
                      subtextColor: _subtextColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildProfileInfoItem(
                      icon: Icons.person_outline_rounded,
                      title: tr.get('full_name_label'),
                      value: fullName,
                      iconBgColor: iconBgColor,
                      iconColor: iconColor,
                      textColor: _textColor,
                      subtextColor: _subtextColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildProfileInfoItem(
                      icon: Icons.notes_rounded,
                      title: tr.get('bio_label'),
                      value: bio.isNotEmpty ? bio : tr.get('not_provided'),
                      iconBgColor: iconBgColor,
                      iconColor: iconColor,
                      textColor: _textColor,
                      subtextColor: _subtextColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildProfileInfoItem(
                      icon: Icons.phone_outlined,
                      title: tr.get('phone_number_label'),
                      value: phone.isNotEmpty ? phone : tr.get('not_provided'),
                      iconBgColor: iconBgColor,
                      iconColor: iconColor,
                      textColor: _textColor,
                      subtextColor: _subtextColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildProfileInfoItem(
                      icon: Icons.email_outlined,
                      title: tr.get('registered_email'),
                      value: email.isNotEmpty ? email : tr.get('not_provided'),
                      iconBgColor: iconBgColor,
                      iconColor: iconColor,
                      textColor: _textColor,
                      subtextColor: _subtextColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildProfileInfoItem(
                      icon: Icons.badge_outlined,
                      title: tr.get('account_role'),
                      value: tr.get('creator_studio_role'),
                      iconBgColor: iconBgColor,
                      iconColor: iconColor,
                      textColor: _textColor,
                      subtextColor: _subtextColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildProfileInfoItem(
                      icon: Icons.verified_rounded,
                      title: tr.get('verification_status'),
                      trailingWidget: _statusBadge(creatorStatus),
                      iconBgColor: isDark ? AppColors.primaryDarkContainer : AppColors.primaryLight,
                      iconColor: AppColors.primaryDark,
                      textColor: _textColor,
                      subtextColor: _subtextColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildLogoInfoRow(
                      logoAsset: 'assets/logos/tele_birr.png',
                      title: tr.get('telebirr'),
                      value: paymentPhone.isNotEmpty
                          ? paymentPhone
                          : tr.get('not_configured'),
                      holderName: telebirrHolder,
                      isPrimary: !isCbePrimary,
                      primaryLabel: tr.get('primary_label'),
                      textColor: _textColor,
                      subtextColor: _subtextColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildLogoInfoRow(
                      logoAsset: 'assets/logos/cbe.jpeg',
                      title: tr.get('cbe'),
                      value: paymentAccount.isNotEmpty
                          ? paymentAccount
                          : tr.get('not_configured'),
                      holderName: cbeHolder,
                      isPrimary: isCbePrimary,
                      primaryLabel: tr.get('primary_label'),
                      textColor: _textColor,
                      subtextColor: _subtextColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildProfileInfoItem(
                      icon: Icons.account_balance_wallet_outlined,
                      title: tr.get('available_balance'),
                      value: '${balanceEtb.toStringAsFixed(2)} ETB',
                      iconBgColor: iconBgColor,
                      iconColor: iconColor,
                      textColor: _textColor,
                      subtextColor: _subtextColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildProfileInfoItem(
                      icon: Icons.check_circle_outline_rounded,
                      title: tr.get('total_paid'),
                      value: '${paidEtb.toStringAsFixed(2)} ETB',
                      iconBgColor: iconBgColor,
                      iconColor: iconColor,
                      textColor: _textColor,
                      subtextColor: _subtextColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildProfileInfoItem(
                      icon: Icons.public_rounded,
                      title: tr.get('country'),
                      value: country == 'ET' ? tr.get('ethiopia') : country,
                      iconBgColor: iconBgColor,
                      iconColor: iconColor,
                      textColor: _textColor,
                      subtextColor: _subtextColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildProfileInfoItem(
                      icon: Icons.language_rounded,
                      title: tr.get('preferred_language'),
                      value: tr.get('current_language_label'),
                      iconBgColor: iconBgColor,
                      iconColor: iconColor,
                      textColor: _textColor,
                      subtextColor: _subtextColor,
                    ),
                    if (createdAt != null) ...[
                      Divider(height: 1, thickness: 1, color: dividerColor),
                      _buildProfileInfoItem(
                        icon: Icons.calendar_today_rounded,
                        title: tr.get('member_since'),
                        value: _formatJoinDate(createdAt),
                        iconBgColor: iconBgColor,
                        iconColor: iconColor,
                        textColor: _textColor,
                        subtextColor: _subtextColor,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _defaultBannerBox() {
    final baseColor = _isDark ? const Color(0xFF1B211A) : const Color(0xFFE8F0DF);
    final accentColor = _isDark
        ? Colors.white.withValues(alpha: 0.05)
        : const Color(0xFF4F6F36).withValues(alpha: 0.08);
    return Container(
      color: baseColor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: -24,
            top: -24,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accentColor,
              ),
            ),
          ),
          Positioned(
            left: -18,
            bottom: -36,
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accentColor,
              ),
            ),
          ),
          Center(
            child: Icon(
              Icons.ondemand_video_outlined,
              color: _isDark
                  ? Colors.white.withValues(alpha: 0.16)
                  : const Color(0xFF3A5228).withValues(alpha: 0.22),
              size: 36,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickAndUploadAvatar() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 600,
        maxHeight: 600,
        imageQuality: 85,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final base64String = 'data:image/jpeg;base64,${base64Encode(bytes)}';

      if (!mounted) return;
      AppToast.showInfo(context, _tr.get('uploading_channel_avatar'));

      final success = await ref.read(creatorProvider.notifier).uploadAvatar(base64String);
      if (!mounted) return;
      if (success) {
        AppToast.showSuccess(context, _tr.get('channel_avatar_updated'));
      } else {
        final err = ref.read(creatorProvider).errorMessage;
        AppToast.showError(context, err ?? _tr.get('failed_upload_picture'));
      }
    } catch (e) {
      if (!mounted) return;
      AppToast.showError(context, ApiException.extractMessage(e));
    }
  }

  Future<void> _pickAndUploadBanner() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        maxHeight: 450,
        imageQuality: 85,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final base64String = 'data:image/jpeg;base64,${base64Encode(bytes)}';

      if (!mounted) return;
      AppToast.showInfo(context, _tr.get('uploading_channel_banner'));

      final success = await ref.read(creatorProvider.notifier).uploadBanner(base64String);
      if (!mounted) return;
      if (success) {
        AppToast.showSuccess(context, _tr.get('channel_banner_updated'));
      } else {
        final err = ref.read(creatorProvider).errorMessage;
        AppToast.showError(context, err ?? _tr.get('failed_upload_banner'));
      }
    } catch (e) {
      if (!mounted) return;
      AppToast.showError(context, ApiException.extractMessage(e));
    }
  }

  Widget _buildLogoInfoRow({
    required String logoAsset,
    required String title,
    required String value,
    String? holderName,
    required bool isPrimary,
    required String primaryLabel,
    required Color textColor,
    required Color subtextColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset(
              logoAsset,
              width: 38,
              height: 38,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                        letterSpacing: -0.2,
                      ),
                    ),
                    if (isPrimary) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          primaryLabel,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: subtextColor,
                  ),
                ),
                if (holderName != null && holderName.trim().isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(
                    holderName.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: subtextColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatJoinDate(String iso) {
    try {
      final dt = DateTime.parse(iso);
      const months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      return '${months[dt.month - 1]} ${dt.year}';
    } catch (_) {
      return iso;
    }
  }

  String _formatCount(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }

  String _formatDuration(int sec) {
    final m = sec ~/ 60;
    final s = sec % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inDays > 30) return '${dt.day}/${dt.month}/${dt.year}';
    if (diff.inDays > 0) return _tr.get('days_ago', {'count': '${diff.inDays}'});
    if (diff.inHours > 0) return _tr.get('hours_ago', {'count': '${diff.inHours}'});
    return _tr.get('just_now');
  }

  String _resolveMediaUrl(String? url) {
    if (url == null || url.isEmpty) return '';
    return url
        .replaceAll(
          '127.0.0.1:9000',
          '${ApiEndpoints.activeHost.split(':').first}:9000',
        )
        .replaceAll(
          'localhost:9000',
          '${ApiEndpoints.activeHost.split(':').first}:9000',
        )
        .replaceAll('127.0.0.1:4000', ApiEndpoints.activeHost)
        .replaceAll('localhost:4000', ApiEndpoints.activeHost);
  }

  Widget _statusBadge(String status) {
    Color bg;
    Color fg;
    String label;
    switch (status) {
      case 'APPROVED':
        bg = _isDark ? Colors.green.withValues(alpha: 0.2) : const Color(0xFFE8F5E9);
        fg = _isDark ? Colors.greenAccent : const Color(0xFF2E7D32);
        label = _tr.get('verified');
        break;
      case 'PENDING_REVIEW':
        bg = _isDark ? Colors.amber.withValues(alpha: 0.2) : const Color(0xFFFFF8E1);
        fg = _isDark ? Colors.amberAccent : const Color(0xFFF57F17);
        label = _tr.get('pending_review');
        break;
      case 'REJECTED':
        bg = _isDark ? Colors.red.withValues(alpha: 0.2) : const Color(0xFFFFEBEE);
        fg = _isDark ? Colors.redAccent : const Color(0xFFC62828);
        label = _tr.get('rejected');
        break;
      case 'SUSPENDED':
        bg = _isDark ? Colors.orange.withValues(alpha: 0.2) : const Color(0xFFFFF3E0);
        fg = _isDark ? Colors.orangeAccent : const Color(0xFFE65100);
        label = status;
        break;
      default:
        bg = _isDark ? Colors.white10 : AppColors.surfaceSubtle;
        fg = _subtextColor;
        label = _tr.get('unverified');
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(color: fg, fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }

  /* National ID KYC warning banner & row commented out — creators verified by default
  Widget _buildVerificationWarningBanner(
    BuildContext context,
    CreatorVerificationStatusModel? status,
  ) {
    final isPending = status?.status == 'PENDING_REVIEW';
    final isRejected = status?.status == 'REJECTED';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isRejected
            ? AppColors.accent.withValues(alpha: 0.12)
            : const Color(0xFFFFB300).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isRejected ? AppColors.accent : const Color(0xFFFFB300),
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isPending
                ? Icons.hourglass_top_rounded
                : (isRejected ? Icons.warning_amber_rounded : Icons.shield_outlined),
            color: isRejected ? AppColors.accent : const Color(0xFFFF8F00),
            size: 26,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isPending
                      ? _tr.get('verification_under_review')
                      : (isRejected
                          ? _tr.get('rejected')
                          : _tr.get('verification_required')),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: isRejected ? AppColors.accent : const Color(0xFFFF8F00),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _tr.get('verification_required_desc'),
                  style: TextStyle(fontSize: 11.5, color: _textColor),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isRejected ? AppColors.accent : const Color(0xFFFFB300),
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => CreatorVerificationModal.show(context),
            child: Text(
              isPending ? _tr.get('pending_review') : _tr.get('verify_now'),
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerificationSettingRow({
    required BuildContext context,
    required CreatorVerificationStatusModel? status,
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color textColor,
    required Color subtextColor,
  }) {
    final isVerified = status?.isVerified ?? false;
    final isPending = status?.status == 'PENDING_REVIEW';
    final isRejected = status?.status == 'REJECTED';

    Color badgeBg;
    Color badgeFg;
    String badgeText;

    if (isVerified) {
      badgeBg = isDark ? const Color(0xFF1E351A) : AppColors.primaryLight;
      badgeFg = AppColors.primaryDark;
      badgeText = _tr.get('verified');
    } else if (isPending) {
      badgeBg = const Color(0xFFFFB300).withValues(alpha: 0.15);
      badgeFg = const Color(0xFFFF8F00);
      badgeText = _tr.get('pending_review');
    } else if (isRejected) {
      badgeBg = AppColors.accent.withValues(alpha: 0.15);
      badgeFg = AppColors.accent;
      badgeText = _tr.get('rejected');
    } else {
      badgeBg = isDark ? Colors.white10 : AppColors.surfaceSubtle;
      badgeFg = subtextColor;
      badgeText = _tr.get('unverified');
    }

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cardBorder),
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        onTap: isVerified ? null : () => CreatorVerificationModal.show(context),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: isVerified
                ? AppColors.primary.withValues(alpha: 0.15)
                : const Color(0xFFFFB300).withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(
            isVerified ? Icons.verified_user_rounded : Icons.shield_outlined,
            color: isVerified ? AppColors.primaryDark : const Color(0xFFFF8F00),
            size: 20,
          ),
        ),
        title: Text(
          _tr.get('kyc_verification_badge'),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: textColor,
          ),
        ),
        subtitle: Text(
          isVerified
              ? _tr.get('kyc_files_approved')
              : _tr.get('upload_kyc_signup_hint'),
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: isVerified ? FontWeight.w600 : FontWeight.w400,
            color: isVerified ? AppColors.primaryDark : subtextColor,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                badgeText,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  color: badgeFg,
                ),
              ),
            ),
            if (!isVerified) ...[
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, color: subtextColor, size: 20),
            ],
          ],
        ),
      ),
    );
  }
  */

  Widget _buildMonetizationProgressCard({
    required double currentWatchHours,
    required double minWatchHours,
    required double watchHoursAboveThreshold,
    required bool isKycVerified,
    required bool meetsWatchHours,
    required bool isMonetized,
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color textColor,
    required Color subtextColor,
  }) {
    final ratio = minWatchHours > 0
        ? (currentWatchHours / minWatchHours).clamp(0.0, 1.0)
        : 1.0;
    final remainingHours = (minWatchHours - currentWatchHours).clamp(0.0, minWatchHours);

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isMonetized
              ? const Color(0xFF00B074).withValues(alpha: 0.45)
              : cardBorder,
        ),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: (isMonetized ? const Color(0xFF00B074) : AppColors.primary)
                      .withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isMonetized ? Icons.workspace_premium_rounded : Icons.trending_up_rounded,
                  color: isMonetized ? const Color(0xFF00B074) : AppColors.primaryDark,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _tr.get('monetization_eligibility'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                    Text(
                      isMonetized
                          ? _tr.get('ready_for_admin_payouts')
                          : '${minWatchHours % 1 == 0 ? minWatchHours.toStringAsFixed(0) : minWatchHours.toStringAsFixed(1)} ${_tr.get('watch_hours')}',
                      style: TextStyle(fontSize: 11.5, color: subtextColor),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (isMonetized ? const Color(0xFF00B074) : AppColors.primary)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${(ratio * 100).toInt()}%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: isMonetized ? const Color(0xFF00B074) : AppColors.primaryDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 10,
              backgroundColor: isDark ? const Color(0xFF2B2B2B) : AppColors.surfaceSubtle,
              valueColor: AlwaysStoppedAnimation<Color>(
                isMonetized ? const Color(0xFF00B074) : AppColors.primaryDark,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${currentWatchHours.toStringAsFixed(2)} / ${minWatchHours % 1 == 0 ? minWatchHours.toStringAsFixed(0) : minWatchHours.toStringAsFixed(1)} ${_tr.get('watch_hours')}',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textColor),
              ),
              Text(
                meetsWatchHours
                    ? '${_tr.get('hours_above_threshold')}: ${watchHoursAboveThreshold.toStringAsFixed(2)} ${_tr.get('hrs_unit')}'
                    : '${remainingHours.toStringAsFixed(1)} ${_tr.get('hrs_unit')}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: meetsWatchHours ? const Color(0xFF00B074) : subtextColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                isKycVerified ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                size: 15,
                color: isKycVerified ? const Color(0xFF00B074) : subtextColor,
              ),
              const SizedBox(width: 6),
              Text(
                '${_tr.get('verification_status')}: ${isKycVerified ? _tr.get('verified') : _tr.get('pending_review')}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: isKycVerified ? const Color(0xFF00B074) : subtextColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFinancialBalanceCard({
    required BuildContext context,
    required double currentBalanceEtb,
    required double totalPaidEtb,
    required CreatorBalanceModel? balance,
    required bool isMonetized,
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color textColor,
    required Color subtextColor,
  }) {
    final effectiveBalance =
        balance != null ? balance.currentBalance : currentBalanceEtb;
    final effectivePaid = totalPaidEtb > 0 ? totalPaidEtb : (balance?.totalWithdrawn ?? 0.0);
    final effectivePending = balance?.pendingWithdrawals ?? 0.0;

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.payments_rounded,
                      color: AppColors.primaryDark,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    _tr.get('payouts_and_settlements'),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.primaryDarkContainer : AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _tr.get('telebirr').contains('ቴ') ? 'ቴሌብር / ሲቢኢ' : 'Telebirr / CBE',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _tr.get('available_balance'),
                      style: TextStyle(fontSize: 11.5, color: subtextColor, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${effectiveBalance.toStringAsFixed(2)} ETB',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: textColor,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 1,
                height: 36,
                color: cardBorder,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _tr.get('total_paid'),
                      style: TextStyle(fontSize: 11.5, color: subtextColor, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${effectivePaid.toStringAsFixed(2)} ETB',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF00B074),
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (effectivePending > 0) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFFB703).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFFB703).withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.hourglass_top_rounded, size: 14, color: Color(0xFFE65100)),
                  const SizedBox(width: 6),
                  Text(
                    '${_tr.get('pending_payout')}: ${effectivePending.toStringAsFixed(2)} ETB',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFE65100),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            _tr.get('credit_from_video_calc_note'),
            style: TextStyle(fontSize: 11.5, color: subtextColor, height: 1.35),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.textPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => CreatorPayoutModal.show(context),
                  icon: const Icon(Icons.account_balance_wallet_rounded, size: 16),
                  label: Text(
                    _tr.get('request_payout'),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textColor,
                    side: BorderSide(color: cardBorder),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => CreatorPayoutModal.show(context, initialTab: 1),
                  child: Text(
                    _tr.get('payment_history'),
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPayoutSettingRow({
    required BuildContext context,
    required Map<String, dynamic>? profile,
    required CreatorBalanceModel? balance,
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color textColor,
    required Color subtextColor,
  }) {
    final stats = profile?['stats'] as Map<String, dynamic>?;
    final currentBal = balance?.currentBalance ??
        (stats?['currentBalance'] as num?)?.toDouble() ??
        0.0;
    final pendingPayout = balance?.pendingWithdrawals ??
        (stats?['pendingPayoutsEtb'] as num?)?.toDouble() ??
        0.0;
    final totalPaid = balance?.totalWithdrawn ??
        (stats?['totalPaidEtb'] as num?)?.toDouble() ??
        0.0;

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cardBorder),
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        onTap: () => CreatorPayoutModal.show(context),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.secondary.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.payments_rounded,
            color: AppColors.secondary,
            size: 20,
          ),
        ),
        title: Text(
          _tr.get('monetization_payout_history'),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: textColor,
          ),
        ),
        subtitle: Text(
          pendingPayout > 0
              ? '${_tr.get('available_balance')}: ${currentBal.toStringAsFixed(2)} ETB • ${_tr.get('pending_payout')}: ${pendingPayout.toStringAsFixed(2)} ETB'
              : '${_tr.get('available_balance')}: ${currentBal.toStringAsFixed(2)} ETB • ${_tr.get('total_paid')}: ${totalPaid.toStringAsFixed(0)} ETB',
          style: TextStyle(fontSize: 11.5, color: subtextColor),
        ),
        trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey, size: 20),
      ),
    );
  }

  void _showNotificationsSheet(BuildContext context) {
    ref.read(creatorProvider.notifier).refreshNotifications();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Consumer(
        builder: (context, ref, _) {
          final state = ref.watch(creatorProvider);
          final tr = ref.watch(appStringsProvider);
          final items = state.notifications;

          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.78,
            ),
            decoration: BoxDecoration(
              color: _isDark ? const Color(0xFF161616) : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _isDark ? Colors.white24 : Colors.black12,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                    child: Row(
                      children: [
                        const Icon(Icons.notifications_active_rounded, color: AppColors.primaryDark),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            tr.get('notifications'),
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: _textColor,
                            ),
                          ),
                        ),
                        if (state.unreadNotificationsCount > 0)
                          TextButton(
                            onPressed: () =>
                                ref.read(creatorProvider.notifier).markAllNotificationsRead(),
                            child: Text(tr.get('mark_all_read')),
                          ),
                        IconButton(
                          icon: Icon(Icons.close_rounded, color: _subtextColor),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: _borderColor),
                  Expanded(
                    child: items.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.notifications_off_outlined,
                                    size: 44, color: _subtextColor.withValues(alpha: 0.4)),
                                const SizedBox(height: 10),
                                Text(
                                  tr.get('no_notifications'),
                                  style: TextStyle(color: _subtextColor, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: items.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final item = items[index];
                              return InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () {
                                  if (!item.isRead) {
                                    ref.read(creatorProvider.notifier).markNotificationRead(item.id);
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: item.isRead
                                        ? _cardBg
                                        : AppColors.primary.withValues(alpha: _isDark ? 0.14 : 0.08),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: item.isRead
                                          ? _borderColor
                                          : AppColors.primaryDark.withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        item.type.contains('REJECT')
                                            ? Icons.warning_amber_rounded
                                            : item.type.contains('PAYOUT')
                                                ? Icons.payments_rounded
                                                : Icons.verified_rounded,
                                        size: 20,
                                        color: item.type.contains('REJECT')
                                            ? AppColors.accent
                                            : AppColors.primaryDark,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    item.title,
                                                    style: TextStyle(
                                                      fontSize: 13.5,
                                                      fontWeight: FontWeight.w800,
                                                      color: _textColor,
                                                    ),
                                                  ),
                                                ),
                                                if (!item.isRead)
                                                  Container(
                                                    width: 8,
                                                    height: 8,
                                                    decoration: const BoxDecoration(
                                                      color: AppColors.accent,
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              item.message,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: _subtextColor,
                                                height: 1.35,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
