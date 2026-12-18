import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../data/models/child_profile_model.dart';
import '../providers/parent_provider.dart';

class ChildControlsModal extends ConsumerStatefulWidget {
  final ChildProfileModel child;

  const ChildControlsModal({super.key, required this.child});

  @override
  ConsumerState<ChildControlsModal> createState() => _ChildControlsModalState();
}

class _ChildControlsModalState extends ConsumerState<ChildControlsModal> {
  int? _dailyLimitMin;
  late bool _enableBedtime;
  TimeOfDay _bedtimeStart = const TimeOfDay(hour: 20, minute: 30);
  TimeOfDay _bedtimeEnd = const TimeOfDay(hour: 6, minute: 30);
  late Set<String> _blockedCategoryIds;

  bool _isLoadingSummary = true;
  bool _isSaving = false;
  int _watchedMinToday = 0;
  List<Map<String, dynamic>> _categories = [];

  @override
  void initState() {
    super.initState();
    _dailyLimitMin = widget.child.dailyLimitMin;
    _enableBedtime =
        widget.child.bedtimeStart != null &&
        widget.child.bedtimeStart!.isNotEmpty;

    if (_enableBedtime && widget.child.bedtimeStart != null) {
      final parts = widget.child.bedtimeStart!.split(':');
      if (parts.length == 2) {
        _bedtimeStart = TimeOfDay(
          hour: int.tryParse(parts[0]) ?? 20,
          minute: int.tryParse(parts[1]) ?? 30,
        );
      }
    }

    if (widget.child.bedtimeEnd != null &&
        widget.child.bedtimeEnd!.isNotEmpty) {
      final parts = widget.child.bedtimeEnd!.split(':');
      if (parts.length == 2) {
        _bedtimeEnd = TimeOfDay(
          hour: int.tryParse(parts[0]) ?? 6,
          minute: int.tryParse(parts[1]) ?? 30,
        );
      }
    }

    _blockedCategoryIds = Set<String>.from(widget.child.blockedCategoryIds);
    _fetchControlsData();
  }

  Future<void> _fetchControlsData() async {
    try {
      final repo = ref.read(parentRepositoryProvider);
      final videoRepo = ref.read(videoRepositoryProvider);
      final results = await Future.wait([
        repo.getChildControls(widget.child.id),
        videoRepo.getCategories(),
      ]);
      final summary = results[0] as Map<String, dynamic>;
      final cats = results[1] as List<Map<String, dynamic>>;

      if (mounted) {
        setState(() {
          _watchedMinToday = (summary['watchedMinToday'] as num?)?.toInt() ?? 0;
          _categories = cats;
          _isLoadingSummary = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingSummary = false);
    }
  }

  String _formatTimeOfDay(TimeOfDay time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _formatDisplayTime(TimeOfDay time) {
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  Future<void> _pickTime(bool isStart) async {
    final initial = isStart ? _bedtimeStart : _bedtimeEnd;
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null && mounted) {
      setState(() {
        if (isStart) {
          _bedtimeStart = picked;
        } else {
          _bedtimeEnd = picked;
        }
      });
    }
  }

  Future<void> _grantQuickBonus(int bonusMin) async {
    final tr = ref.read(appStringsProvider);
    try {
      final repo = ref.read(parentRepositoryProvider);
      await repo.grantBonusScreenTime(widget.child.id, bonusMin);
      await _fetchControlsData();
      if (mounted) {
        AppToast.showSuccess(
          context,
          tr.get('bonus_minutes_child_toast', {
            'min': '$bonusMin',
            'name': widget.child.nickname,
          }),
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, ApiException.extractMessage(e));
      }
    }
  }

  Future<void> _handleSave() async {
    setState(() => _isSaving = true);
    final tr = ref.read(appStringsProvider);
    try {
      final success = await ref
          .read(parentProvider.notifier)
          .updateChildControls(
            widget.child.id,
            dailyLimitMin: _dailyLimitMin,
            bedtimeStart: _enableBedtime
                ? _formatTimeOfDay(_bedtimeStart)
                : null,
            bedtimeEnd: _enableBedtime ? _formatTimeOfDay(_bedtimeEnd) : null,
            blockedCategoryIds: _blockedCategoryIds.toList(),
          );

      if (mounted) {
        if (success) {
          Navigator.pop(context);
          AppToast.showSuccess(
            context,
            tr.get('child_controls_updated', {'name': widget.child.nickname}),
          );
        } else {
          final err = ref.read(parentProvider).errorMessage;
          AppToast.showError(
            context,
            (err != null && err.isNotEmpty)
                ? err
                : tr.get('failed_update_controls'),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, ApiException.extractMessage(e));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(appStringsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final cardBg = isDark ? const Color(0xFF262626) : AppColors.surfaceSubtle;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor = isDark
        ? const Color(0xFF9CA3AF)
        : AppColors.textSecondary;
    final borderColor = isDark ? const Color(0xFF333333) : AppColors.border;

    final limitVal = _dailyLimitMin ?? 0;
    final progressRatio = limitVal > 0
        ? (_watchedMinToday / limitVal).clamp(0.0, 1.0)
        : 0.0;

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (ctx, scrollController) => Container(
        decoration: BoxDecoration(
          color: sheetBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            // Handle bar
            const SizedBox(height: 12),
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: borderColor,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 14),

            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.tune_rounded,
                      color: AppColors.secondary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr.get('child_controls_title', {'name': widget.child.nickname}),
                          style: GoogleFonts.outfit(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                        Text(
                          tr.get('child_controls_subtitle'),
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: subtextColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: textColor),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),

            // Content List
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 18,
                ),
                children: [
                  // 1. Live Screen Time Usage Today Card
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.hourglass_top_rounded,
                                  size: 18,
                                  color: AppColors.primaryDark,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  tr.get('child_screen_time_title', {'name': widget.child.nickname}),
                                  style: GoogleFonts.outfit(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: textColor,
                                  ),
                                ),
                              ],
                            ),
                            if (_isLoadingSummary)
                              const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            else
                              Text(
                                _dailyLimitMin == null || _dailyLimitMin == 0
                                    ? '$_watchedMinToday ${tr.get('minutes')} (${tr.get('unlimited')})'
                                    : '$_watchedMinToday / $_dailyLimitMin ${tr.get('minutes')}',
                                style: GoogleFonts.outfit(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                  color: (_dailyLimitMin != null && _dailyLimitMin! > 0 && progressRatio >= 1.0)
                                      ? Colors.red
                                      : AppColors.primaryDark,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Progress Bar
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: LinearProgressIndicator(
                            value: progressRatio,
                            minHeight: 10,
                            backgroundColor: isDark
                                ? const Color(0xFF333333)
                                : const Color(0xFFE5EDE0),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              progressRatio >= 1.0
                                  ? Colors.red
                                  : (progressRatio >= 0.8
                                        ? Colors.orange
                                        : AppColors.primary),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Quick Bonus Actions
                        Row(
                          children: [
                            Text(
                              tr.get('quick_bonus'),
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: subtextColor,
                              ),
                            ),
                            const SizedBox(width: 10),
                            GestureDetector(
                              onTap: () => _grantQuickBonus(15),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.18,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppColors.primary),
                                ),
                                child: Text(
                                  tr.get('bonus_15_min'),
                                  style: GoogleFonts.outfit(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () => _grantQuickBonus(30),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.secondary.withValues(
                                    alpha: 0.18,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppColors.secondary,
                                  ),
                                ),
                                child: Text(
                                  tr.get('bonus_30_min'),
                                  style: GoogleFonts.outfit(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.secondary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 2. Daily Limit Slider & Presets
                  Text(
                    tr.get('daily_screen_time_limit'),
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Presets (null = Unlimited)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [null, 30, 45, 60, 90, 120, 180].map((preset) {
                      final isSelected = _dailyLimitMin == preset ||
                          (preset == null && _dailyLimitMin == 0);
                      final label = preset == null
                          ? tr.get('unlimited')
                          : (preset < 60
                              ? '$preset m'
                              : (preset % 60 == 0
                                  ? '${preset ~/ 60} h'
                                  : '${preset ~/ 60}h ${preset % 60}m'));
                      return GestureDetector(
                        onTap: () => setState(() => _dailyLimitMin = preset),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected ? AppColors.primary : cardBg,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primary
                                  : borderColor,
                            ),
                          ),
                          child: Text(
                            label,
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              fontWeight: isSelected
                                  ? FontWeight.w900
                                  : FontWeight.w600,
                              color: isSelected
                                  ? const Color(0xFF191D17)
                                  : subtextColor,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),

                  // Slider (active when a finite daily limit is chosen)
                  if (_dailyLimitMin != null && _dailyLimitMin! > 0)
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: AppColors.primary,
                        inactiveTrackColor: isDark
                            ? const Color(0xFF333333)
                            : const Color(0xFFE5EDE0),
                        thumbColor: AppColors.primaryDark,
                        overlayColor: AppColors.primary.withValues(alpha: 0.2),
                        trackHeight: 5,
                      ),
                      child: Slider(
                        value: _dailyLimitMin!.toDouble().clamp(15, 240),
                        min: 15,
                        max: 240,
                        divisions: 15,
                        label: tr.get('minutes_unit_short', {'min': '$_dailyLimitMin'}),
                        onChanged: (val) =>
                            setState(() => _dailyLimitMin = val.toInt()),
                      ),
                    ),
                  const SizedBox(height: 20),

                  // 3. Bedtime Schedule Section
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.bedtime_rounded,
                                  size: 20,
                                  color: Colors.amber,
                                ),
                                const SizedBox(width: 10),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tr.get('bedtime_blackout'),
                                      style: GoogleFonts.outfit(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: textColor,
                                      ),
                                    ),
                                    Text(
                                      tr.get('bedtime_blackout_desc'),
                                      style: GoogleFonts.outfit(
                                        fontSize: 11,
                                        color: subtextColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Switch(
                              value: _enableBedtime,
                              activeThumbColor: AppColors.primary,
                              onChanged: (val) =>
                                  setState(() => _enableBedtime = val),
                            ),
                          ],
                        ),

                        if (_enableBedtime) ...[
                          const SizedBox(height: 16),
                          const Divider(height: 1),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              // Start Time Button
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => _pickTime(true),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                      horizontal: 14,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF1E1E1E)
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: borderColor),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          tr.get('bedtime_starts'),
                                          style: GoogleFonts.outfit(
                                            fontSize: 11,
                                            color: subtextColor,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.nightlight_round,
                                              size: 16,
                                              color: Colors.amber,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              _formatDisplayTime(_bedtimeStart),
                                              style: GoogleFonts.outfit(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w800,
                                                color: textColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),

                              // End Time Button
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => _pickTime(false),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                      horizontal: 14,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF1E1E1E)
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: borderColor),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          tr.get('wakeup_ends'),
                                          style: GoogleFonts.outfit(
                                            fontSize: 11,
                                            color: subtextColor,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.wb_sunny_rounded,
                                              size: 16,
                                              color: Colors.orange,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              _formatDisplayTime(_bedtimeEnd),
                                              style: GoogleFonts.outfit(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w800,
                                                color: textColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 4. Category Blacklist Section
                  Text(
                    tr.get('category_blacklist'),
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tr.get('category_blacklist_desc'),
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: subtextColor,
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (_categories.isEmpty)
                    Text(
                      tr.get('no_categories_available'),
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        color: subtextColor,
                      ),
                    )
                  else
                    ..._categories.map((cat) {
                      final catId = cat['id'] as String;
                      final catName = cat['name'] as String? ?? 'Category';
                      final isBlocked = _blockedCategoryIds.contains(catId);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isBlocked
                                ? Colors.red.withValues(alpha: 0.5)
                                : borderColor,
                          ),
                        ),
                        child: SwitchListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          title: Text(
                            catName,
                            style: GoogleFonts.outfit(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: isBlocked ? Colors.red : textColor,
                            ),
                          ),
                          subtitle: Text(
                            isBlocked
                                ? tr.get('blocked_for_child')
                                : tr.get('allowed'),
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              color: isBlocked
                                  ? Colors.red
                                  : AppColors.primaryDark,
                            ),
                          ),
                          value: !isBlocked,
                          activeThumbColor: AppColors.primary,
                          onChanged: (allowed) {
                            setState(() {
                              if (allowed) {
                                _blockedCategoryIds.remove(catId);
                              } else {
                                _blockedCategoryIds.add(catId);
                              }
                            });
                          },
                        ),
                      );
                    }),

                  const SizedBox(height: 24),
                ],
              ),
            ),

            // Save Button
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: const Color(0xFF191D17),
                  minimumSize: const Size(double.infinity, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  elevation: 2,
                ),
                icon: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_circle_rounded),
                label: Text(
                  tr.get('save_controls'),
                  style: GoogleFonts.outfit(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                onPressed: _isSaving ? null : _handleSave,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
