import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/ethiopian_heroes.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/widgets/kid_button.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../data/models/child_profile_model.dart';
import '../providers/parent_provider.dart';

class AddChildFullScreen extends ConsumerStatefulWidget {
  final Future<String?> Function(BuildContext context, WidgetRef ref)
      onPickAvatarSheet;

  const AddChildFullScreen({
    super.key,
    required this.onPickAvatarSheet,
  });

  static Future<void> show(
    BuildContext context, {
    required Future<String?> Function(BuildContext context, WidgetRef ref)
        onPickAvatarSheet,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => AddChildFullScreen(onPickAvatarSheet: onPickAvatarSheet),
      ),
    );
  }

  @override
  ConsumerState<AddChildFullScreen> createState() => _AddChildFullScreenState();
}

class _AddChildFullScreenState extends ConsumerState<AddChildFullScreen> {
  final _nicknameController = TextEditingController();
  String _selectedAgeBand = 'PRESCHOOL';
  String? _childAvatarUrl = EthiopianHeroes.all.first.avatarUrl;
  bool _isSaving = false;

  @override
  void dispose() {
    _nicknameController.dispose();
    super.dispose();
  }

  Future<void> _handleSave(AppStrings tr) async {
    final nickname = _nicknameController.text.trim();
    if (nickname.isEmpty) {
      AppToast.showError(
        context,
        tr.get('enter_child_name_error'),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final newChild = ChildProfileModel(
        id: '',
        parentId: '',
        nickname: nickname,
        avatarUrl: _childAvatarUrl,
        ageBand: _selectedAgeBand,
        dailyLimitMin: null,
      );

      final success = await ref.read(parentProvider.notifier).addChild(newChild);
      if (mounted) {
        if (success) {
          Navigator.of(context).pop();
        } else {
          final err = ref.read(parentProvider).errorMessage;
          AppToast.showError(
            context,
            (err != null && err.isNotEmpty)
                ? err
                : ref.read(appStringsProvider).get('failed_add_child_profile'),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, ApiException.extractMessage(e));
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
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
    final inputFill = isDark ? const Color(0xFF2A2A2A) : AppColors.surfaceSubtle;
    final currentAgeColor = AppColors.getAgeBandColor(_selectedAgeBand);

    // Selected hero details if currently matching
    EthiopianHero? selectedHero;
    try {
      selectedHero = EthiopianHeroes.all.firstWhere(
        (h) => h.avatarUrl == _childAvatarUrl,
      );
    } catch (_) {}

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: cardColor,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.close_rounded, color: textColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          tr.get('add_child_profile'),
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: textColor,
            letterSpacing: -0.2,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton(
              onPressed: _isSaving ? null : () => _handleSave(tr),
              child: _isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primaryDark,
                      ),
                    )
                  : Text(
                      tr.get('save'),
                      style: GoogleFonts.outfit(
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Hero Avatar Preview Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: borderColor),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  GestureDetector(
                    onTap: () async {
                      final picked = await widget.onPickAvatarSheet(context, ref);
                      if (picked != null && mounted) {
                        setState(() => _childAvatarUrl = picked);
                      }
                    },
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: currentAgeColor,
                              width: 3.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: currentAgeColor.withValues(alpha: 0.25),
                                blurRadius: 16,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: CircleAvatar(
                            radius: 46,
                            backgroundColor:
                                currentAgeColor.withValues(alpha: 0.2),
                            backgroundImage: (_childAvatarUrl != null &&
                                    _childAvatarUrl!.isNotEmpty)
                                ? NetworkImage(
                                    ApiEndpoints.resolveUrl(_childAvatarUrl!))
                                : null,
                            child: (_childAvatarUrl == null ||
                                    _childAvatarUrl!.isEmpty)
                                ? Icon(
                                    Icons.add_a_photo_rounded,
                                    color: currentAgeColor,
                                    size: 34,
                                  )
                                : null,
                          ),
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: currentAgeColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: cardColor, width: 2.5),
                            ),
                            child: const Icon(
                              Icons.camera_alt_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Hero Badge or Character Subtitle
                  if (selectedHero != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: selectedHero.badgeColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selectedHero.badgeColor.withValues(alpha: 0.4),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        '${selectedHero.localizedName(tr)} • ${selectedHero.localizedTitle(tr)}',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: selectedHero.badgeColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],

                  // 2. Ethiopian Hero Avatars Section
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.stars_rounded,
                            size: 16,
                            color: AppColors.primaryDark,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            tr.get('ethiopian_heroes'),
                            style: GoogleFonts.outfit(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                        ],
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                        ),
                        onPressed: () async {
                          final picked =
                              await widget.onPickAvatarSheet(context, ref);
                          if (picked != null && mounted) {
                            setState(() => _childAvatarUrl = picked);
                          }
                        },
                        icon: const Icon(Icons.photo_library_rounded, size: 14),
                        label: Text(
                          tr.get('more_camera'),
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Horizontal Ethiopian Heroes Strip
                  SizedBox(
                    height: 104,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: EthiopianHeroes.all.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final hero = EthiopianHeroes.all[index];
                        final isPicked = _childAvatarUrl == hero.avatarUrl;

                        return GestureDetector(
                          onTap: () => setState(() => _childAvatarUrl = hero.avatarUrl),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(2.5),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isPicked
                                        ? AppColors.primary
                                        : borderColor,
                                    width: isPicked ? 2.8 : 1.2,
                                  ),
                                  boxShadow: isPicked
                                      ? [
                                          BoxShadow(
                                            color: AppColors.primary
                                                .withValues(alpha: 0.4),
                                            blurRadius: 8,
                                            offset: const Offset(0, 2),
                                          ),
                                        ]
                                      : null,
                                ),
                                child: Stack(
                                  children: [
                                    CircleAvatar(
                                      radius: 26,
                                      backgroundColor: hero.badgeColor
                                          .withValues(alpha: 0.15),
                                      backgroundImage:
                                          NetworkImage(hero.avatarUrl),
                                    ),
                                    if (isPicked)
                                      Positioned(
                                        bottom: 0,
                                        right: 0,
                                        child: Container(
                                          padding: const EdgeInsets.all(2),
                                          decoration: const BoxDecoration(
                                            color: AppColors.primary,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.check,
                                            size: 11,
                                            color: Color(0xFF191D17),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              SizedBox(
                                width: 68,
                                child: Text(
                                  hero.localizedName(tr),
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(
                                    fontSize: 10.5,
                                    fontWeight: isPicked
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: isPicked ? textColor : subtextColor,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 68,
                                child: Text(
                                  hero.localizedTitle(tr),
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.outfit(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w500,
                                    color: isPicked
                                        ? hero.badgeColor
                                        : subtextColor.withValues(alpha: 0.7),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // 3. Child Nickname Input
            Text(
              tr.get('child_nickname'),
              style: GoogleFonts.outfit(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nicknameController,
              style: GoogleFonts.outfit(
                color: textColor,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
              decoration: InputDecoration(
                hintText: tr.get('child_nickname_hint'),
                hintStyle: GoogleFonts.outfit(
                  color: subtextColor.withValues(alpha: 0.6),
                ),
                filled: true,
                fillColor: inputFill,
                prefixIcon: Icon(
                  Icons.person_rounded,
                  color: currentAgeColor,
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: currentAgeColor, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 28),

            // 4. Age Category & Range Tag
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  tr.get('age_band'),
                  style: GoogleFonts.outfit(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: currentAgeColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    tr.getAgeBandRange(_selectedAgeBand),
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: currentAgeColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Age Category Selectable Cards
            _buildAgeBandCard(
              band: 'TODDLER',
              title: tr.get('toddler'),
              range: tr.get('toddler_range'),
              description: tr.get('toddler_desc'),
              icon: Icons.child_care_rounded,
              color: const Color(0xFF66BB6A),
              textColor: textColor,
              subtextColor: subtextColor,
              cardColor: cardColor,
              borderColor: borderColor,
            ),
            const SizedBox(height: 10),
            _buildAgeBandCard(
              band: 'PRESCHOOL',
              title: tr.get('preschool'),
              range: tr.get('preschool_range'),
              description: tr.get('preschool_desc'),
              icon: Icons.toys_rounded,
              color: const Color(0xFF42A5F5),
              textColor: textColor,
              subtextColor: subtextColor,
              cardColor: cardColor,
              borderColor: borderColor,
            ),
            const SizedBox(height: 10),
            _buildAgeBandCard(
              band: 'SCHOOL_AGE',
              title: tr.get('school_age'),
              range: tr.get('school_age_range'),
              description: tr.get('school_age_desc'),
              icon: Icons.school_rounded,
              color: const Color(0xFFFFA726),
              textColor: textColor,
              subtextColor: subtextColor,
              cardColor: cardColor,
              borderColor: borderColor,
            ),
            const SizedBox(height: 10),
            _buildAgeBandCard(
              band: 'PRE_TEEN',
              title: tr.get('pre_teen'),
              range: tr.get('pre_teen_range'),
              description: tr.get('pre_teen_desc'),
              icon: Icons.rocket_launch_rounded,
              color: const Color(0xFFAB47BC),
              textColor: textColor,
              subtextColor: subtextColor,
              cardColor: cardColor,
              borderColor: borderColor,
            ),
            const SizedBox(height: 32),

            const SizedBox(height: 24),

            // Save Button
            KidButton(
              label: tr.get('save_profile'),
              icon: Icons.check_circle_rounded,
              isLoading: _isSaving,
              onPressed: () => _handleSave(tr),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildAgeBandCard({
    required String band,
    required String title,
    required String range,
    required String description,
    required IconData icon,
    required Color color,
    required Color textColor,
    required Color subtextColor,
    required Color cardColor,
    required Color borderColor,
  }) {
    final isSelected = _selectedAgeBand == band;

    return GestureDetector(
      onTap: () => setState(() => _selectedAgeBand = band),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? color.withValues(alpha: 0.12) : cardColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? color : borderColor,
            width: isSelected ? 2.2 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.2),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: isSelected ? 0.25 : 0.15),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 24),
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
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          range,
                          style: GoogleFonts.outfit(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    description,
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      color: subtextColor,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? color : Colors.transparent,
                border: Border.all(
                  color: isSelected ? color : subtextColor.withValues(alpha: 0.5),
                  width: 2,
                ),
              ),
              child: isSelected
                  ? const Icon(Icons.check, size: 16, color: Colors.white)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
