import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/network/api_exceptions.dart';
import '../providers/parent_provider.dart';
import 'pin_verification_dialog.dart';

class ChildLockoutScreen extends ConsumerStatefulWidget {
  final String lockoutReason; // 'DAILY_LIMIT_EXCEEDED' or 'BEDTIME_LOCKOUT'
  final String? childNickname;
  final int? dailyLimitMin;
  final int? watchedMin;
  final String? bedtimeStart;
  final String? bedtimeEnd;

  const ChildLockoutScreen({
    super.key,
    required this.lockoutReason,
    this.childNickname,
    this.dailyLimitMin,
    this.watchedMin,
    this.bedtimeStart,
    this.bedtimeEnd,
  });

  @override
  ConsumerState<ChildLockoutScreen> createState() => _ChildLockoutScreenState();
}

class _ChildLockoutScreenState extends ConsumerState<ChildLockoutScreen> {
  bool _isUnlocking = false;

  bool get _isBedtime => widget.lockoutReason == 'BEDTIME_LOCKOUT';

  void _handleParentUnlock() async {
    final tr = ref.read(appStringsProvider);
    final isPinVerified = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PinVerificationDialog(),
    );

    if (isPinVerified == true && mounted) {
      _showUnlockOptionsSheet(tr);
    }
  }

  void _showUnlockOptionsSheet(AppStrings tr) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final parentState = ref.read(parentProvider);
    final activeChild = parentState.activeChild;

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.verified_user_rounded,
                      color: AppColors.primaryDark,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr.get('parent_access_granted'),
                          style: GoogleFonts.outfit(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          tr.get('choose_action_for_child', {
                            'name': activeChild?.nickname ?? tr.get('kid_default_name'),
                          }),
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: isDark ? const Color(0xFF9CA3AF) : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close_rounded,
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    ),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Bonus 15 min
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                tileColor: isDark ? const Color(0xFF262626) : AppColors.surfaceSubtle,
                leading: const Icon(Icons.add_circle_outline_rounded, color: AppColors.primaryDark),
                title: Text(
                  tr.get('grant_15_min_bonus'),
                  style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  tr.get('temp_extension_today'),
                  style: GoogleFonts.outfit(fontSize: 11),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  if (activeChild != null) {
                    await _grantBonus(activeChild.id, 15);
                  }
                },
              ),
              const SizedBox(height: 10),

              // Bonus 30 min
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                tileColor: isDark ? const Color(0xFF262626) : AppColors.surfaceSubtle,
                leading: const Icon(Icons.more_time_rounded, color: AppColors.secondary),
                title: Text(
                  tr.get('grant_30_min_bonus'),
                  style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  tr.get('half_hour_extension'),
                  style: GoogleFonts.outfit(fontSize: 11),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  if (activeChild != null) {
                    await _grantBonus(activeChild.id, 30);
                  }
                },
              ),
              const SizedBox(height: 10),

              // Go to Parent Dashboard
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                tileColor: isDark ? const Color(0xFF262626) : AppColors.surfaceSubtle,
                leading: const Icon(Icons.settings_rounded, color: AppColors.accent),
                title: Text(
                  tr.get('open_parent_dashboard'),
                  style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  tr.get('modify_limits_schedules'),
                  style: GoogleFonts.outfit(fontSize: 11),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  context.go('/parent-dashboard');
                },
              ),
              const SizedBox(height: 10),

              // Switch Profile
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                tileColor: isDark ? const Color(0xFF262626) : AppColors.surfaceSubtle,
                leading: const Icon(Icons.switch_account_rounded, color: Colors.blue),
                title: Text(
                  tr.get('switch_child_profile'),
                  style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  context.go('/select-child');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _grantBonus(String childId, int bonusMin) async {
    setState(() => _isUnlocking = true);
    try {
      final repo = ref.read(parentRepositoryProvider);
      await repo.grantBonusScreenTime(childId, bonusMin);
      if (mounted) {
        AppToast.showSuccess(
          context,
          ref.read(appStringsProvider).get('bonus_minutes_toast', {'min': '$bonusMin'}),
        );
        // Pop back to continue watching or browsing
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        } else {
          context.go('/kids-home');
        }
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, ApiException.extractMessage(e));
      }
    } finally {
      if (mounted) setState(() => _isUnlocking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(appStringsProvider);
    final activeChild = ref.watch(parentProvider).activeChild;
    final nickname = widget.childNickname ?? activeChild?.nickname ?? tr.get('kid_default_name');

    final bgGradient = _isBedtime
        ? const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0F172A), Color(0xFF1E1B4B), Color(0xFF020617)],
          )
        : const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF97316), Color(0xFFFB923C), Color(0xFFFEF08A)],
          );

    final title = _isBedtime
        ? tr.get('its_bedtime')
        : tr.get('times_up_today');

    final message = _isBedtime
        ? tr.get('bedtime_lockout_msg', {'name': nickname})
        : tr.get('daily_limit_lockout_msg');

    final icon = _isBedtime ? Icons.bedtime_rounded : Icons.alarm_rounded;
    final iconColor = _isBedtime ? const Color(0xFFFDE047) : Colors.white;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: bgGradient),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Column(
              children: [
                // Top close / exit button
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    icon: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.25),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.close_rounded, color: Colors.white, size: 22),
                    ),
                    onPressed: () {
                      if (Navigator.canPop(context)) {
                        Navigator.pop(context);
                      } else {
                        context.go('/kids-home');
                      }
                    },
                  ),
                ),

                const Spacer(flex: 1),

                // Friendly Animated Icon Container
                Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: (_isBedtime ? Colors.amber : Colors.orange).withValues(alpha: 0.35),
                        blurRadius: 36,
                        spreadRadius: 6,
                      ),
                    ],
                  ),
                  child: Center(
                    child: Icon(
                      icon,
                      size: 78,
                      color: iconColor,
                    ),
                  ),
                ),

                const SizedBox(height: 28),

                // Main Title
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: -0.5,
                  ),
                ),

                const SizedBox(height: 14),

                // Description
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withValues(alpha: 0.9),
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 24),

                // Schedule details badge
                if (_isBedtime && widget.bedtimeStart != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.nightlight_round, color: Colors.amber, size: 16),
                        const SizedBox(width: 8),
                        Text(
                          '${widget.bedtimeStart} - ${widget.bedtimeEnd ?? "06:30"}',
                          style: GoogleFonts.outfit(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else if (widget.dailyLimitMin != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.timer_rounded, color: Colors.white, size: 16),
                        const SizedBox(width: 8),
                        Text(
                          tr.get('minutes_used_today', {
                            'watched': '${widget.watchedMin ?? widget.dailyLimitMin}',
                            'limit': '${widget.dailyLimitMin}',
                          }),
                          style: GoogleFonts.outfit(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const Spacer(flex: 2),

                // Action Buttons
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF191D17),
                    minimumSize: const Size(double.infinity, 54),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    elevation: 4,
                  ),
                  icon: _isUnlocking
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        )
                      : const Icon(Icons.lock_open_rounded, color: AppColors.primaryDark),
                  label: Text(
                    tr.get('parent_unlock_pin'),
                    style: GoogleFonts.outfit(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  onPressed: _isUnlocking ? null : _handleParentUnlock,
                ),

                const SizedBox(height: 12),

                // Secondary Button: Switch Child
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white.withValues(alpha: 0.9),
                    minimumSize: const Size(double.infinity, 44),
                  ),
                  child: Text(
                    tr.get('switch_child_profile'),
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: () => context.go('/select-child'),
                ),

                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
