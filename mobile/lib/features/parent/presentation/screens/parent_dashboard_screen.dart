import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/constants/ethiopian_heroes.dart';
import '../../../../core/localization/app_language_provider.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/widgets/age_band_badge.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../subscription/presentation/providers/subscription_provider.dart';
import '../../../subscription/presentation/screens/subscription_modal.dart';
import '../../data/models/child_profile_model.dart';
import '../providers/parent_provider.dart';
import 'add_child_full_screen.dart';
import 'child_controls_modal.dart';

class ParentDashboardScreen extends ConsumerWidget {
  const ParentDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tr = ref.watch(appStringsProvider);
    final parentState = ref.watch(parentProvider);
    final authState = ref.watch(authProvider);
    final subState = ref.watch(subscriptionProvider);
    final currentSub = subState.subscription;
    final hasActiveSub = currentSub?.hasActiveSubscription ?? false;

    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final bgColor = isDark ? const Color(0xFF121212) : AppColors.background;
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor = isDark ? const Color(0xFFB0B0B0) : AppColors.textSecondary;
    final dividerColor = isDark ? const Color(0xFF2E2E2E) : AppColors.border;
    final iconBgColor = isDark ? const Color(0xFF262626) : AppColors.surfaceSubtle;
    final iconColor = isDark ? AppColors.primary : AppColors.primaryDark;
    final chevronColor = isDark ? const Color(0xFF6B7280) : AppColors.textSecondary.withValues(alpha: 0.6);

    final user = authState.user;
    final displayName = (user?.fullName != null && user!.fullName!.trim().isNotEmpty)
        ? user.fullName!.replaceAll(RegExp(r'(\\n|/n|\r|\n)'), ' ').trim()
        : tr.get('parent_account');
    final contactInfo = (user?.phone != null && user!.phone!.trim().isNotEmpty)
        ? user.phone!.replaceAll(RegExp(r'(\\n|/n|\r|\n)'), ' ').trim()
        : (user?.email ?? '').replaceAll(RegExp(r'(\\n|/n|\r|\n)'), ' ').trim();

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 20,
            color: textColor,
          ),
          tooltip: tr.get('enter_kids_mode'),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/kids-home');
            }
          },
        ),
        title: Text(
          tr.get('profile'),
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: textColor,
            letterSpacing: -0.2,
          ),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Column(
          children: [
            const SizedBox(height: 8),

            // 1. Centered Profile Avatar in Brand Theme
            Center(
              child: GestureDetector(
                onTap: () => _showAvatarPickerSheet(context, ref, isParent: true),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isDark ? AppColors.primaryDarkContainer : AppColors.primaryLight,
                        border: Border.all(
                          color: isDark ? AppColors.primaryDarkBorder : AppColors.border,
                          width: 2.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: (user?.avatarUrl != null && user!.avatarUrl!.trim().isNotEmpty)
                            ? Image.network(
                                ApiEndpoints.resolveUrl(user.avatarUrl!),
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    _buildAvatarFallback(displayName, isDark),
                              )
                            : _buildAvatarFallback(displayName, isDark),
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: cardColor, width: 2.5),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.15),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.camera_alt_rounded,
                          size: 14,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // 2. User Name & Contact Details
            Text(
              displayName,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: textColor,
                letterSpacing: -0.3,
              ),
            ),
            if (contactInfo.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                contactInfo,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: subtextColor,
                ),
              ),
            ],

            const SizedBox(height: 20),

            // Ethio Kids Premium Subscription Card
            _buildSubscriptionCard(
              context: context,
              ref: ref,
              subState: subState,
              isDark: isDark,
              cardColor: cardColor,
              textColor: textColor,
              subtextColor: subtextColor,
              dividerColor: dividerColor,
              tr: tr,
            ),

            const SizedBox(height: 24),

            // 3. Section 1: Settings & Family Controls Card
            _buildSectionHeader(tr.get('settings_and_controls'), textColor),
            Container(
              decoration: BoxDecoration(
                color: cardColor,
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
                  // Item: Account Info (opens full account details sheet)
                  _buildProfileMenuItem(
                    icon: Icons.account_circle_outlined,
                    title: tr.get('account_info'),
                    iconBgColor: iconBgColor,
                    iconColor: iconColor,
                    textColor: textColor,
                    chevronColor: chevronColor,
                    onTap: () => _showAccountInfoSheet(context, ref),
                  ),
                  Divider(height: 1, thickness: 1, color: dividerColor),

                  // Item: Subscription Management
                  _buildProfileMenuItem(
                    icon: Icons.workspace_premium_rounded,
                    title: tr.get('subscription'),
                    trailingBadge: hasActiveSub
                        ? tr.get('plan_days_short', {
                            'plan': tr.translatePlanName(currentSub!.planName),
                            'days': '${currentSub.daysRemaining}',
                          })
                        : tr.get('no_active_subscription'),
                    iconBgColor: const Color(0xFFFFB300).withValues(alpha: 0.15),
                    iconColor: const Color(0xFFFFB300),
                    textColor: textColor,
                    chevronColor: chevronColor,
                    onTap: () => SubscriptionModal.show(context),
                  ),
                  Divider(height: 1, thickness: 1, color: dividerColor),

                  // Item 1: Child Profiles
                  _buildProfileMenuItem(
                    icon: Icons.child_care_rounded,
                    title: tr.get('child_profiles'),
                    trailingBadge: '${parentState.children.length} ${tr.get('active_profiles')}',
                    iconBgColor: iconBgColor,
                    iconColor: iconColor,
                    textColor: textColor,
                    chevronColor: chevronColor,
                    onTap: () => _showChildProfilesSheet(context, ref),
                  ),
                  Divider(height: 1, thickness: 1, color: dividerColor),

                  // Item 2: Add Child Profile
                  _buildProfileMenuItem(
                    icon: Icons.person_add_alt_1_rounded,
                    title: tr.get('add_child'),
                    iconBgColor: iconBgColor,
                    iconColor: iconColor,
                    textColor: textColor,
                    chevronColor: chevronColor,
                    onTap: () => AddChildFullScreen.show(
                      context,
                      onPickAvatarSheet: (c, r) => _showAvatarSelectionSheet(c, r),
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: dividerColor),

                  // Item 4: Language Selection (Opens Popup Dialog)
                  _buildProfileMenuItem(
                    icon: Icons.language_rounded,
                    title: tr.get('language'),
                    trailingBadge: tr.get('current_language_label'),
                    iconBgColor: iconBgColor,
                    iconColor: iconColor,
                    textColor: textColor,
                    chevronColor: chevronColor,
                    onTap: () => _showLanguageSelectorPopup(context, ref),
                  ),
                  Divider(height: 1, thickness: 1, color: dividerColor),

                  // Item 5: App Appearance (Dark Mode)
                  _buildProfileMenuItem(
                    icon: isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                    title: tr.get('app_appearance'),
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
                    textColor: textColor,
                    chevronColor: chevronColor,
                    onTap: () => ref.read(themeModeProvider.notifier).toggleTheme(),
                  ),
                  Divider(height: 1, thickness: 1, color: dividerColor),

                  // Item 6: Return to Kids Mode
                  _buildProfileMenuItem(
                    icon: Icons.play_circle_outline_rounded,
                    title: tr.get('enter_kids_mode'),
                    iconBgColor: isDark ? AppColors.primaryDarkContainer : AppColors.primaryLight,
                    iconColor: isDark ? const Color(0xFF81C784) : AppColors.primaryDark,
                    textColor: isDark ? const Color(0xFFA5D6A7) : AppColors.primaryDark,
                    chevronColor: isDark ? const Color(0xFF81C784) : AppColors.primaryDark,
                    onTap: () => context.go('/kids-home'),
                  ),
                  Divider(height: 1, thickness: 1, color: dividerColor),

                  // Item 7: Log Out (Red Styled Row from Screenshot)
                  _buildProfileMenuItem(
                    icon: Icons.power_settings_new_rounded,
                    title: tr.get('log_out'),
                    iconBgColor: isDark ? const Color(0xFF381A1A) : AppColors.accent.withValues(alpha: 0.12),
                    iconColor: AppColors.accent,
                    textColor: AppColors.accent,
                    chevronColor: AppColors.accent.withValues(alpha: 0.5),
                    onTap: () => _confirmLogout(context, ref),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
          ],
        ),
      ),

      // 4. Standard App Bottom Navigation Bar (Matches Kids Home)
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: cardColor,
          border: Border(
            top: BorderSide(color: dividerColor, width: 0.8),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: BottomNavigationBar(
          currentIndex: 3, // Parent tab selected!
          type: BottomNavigationBarType.fixed,
          backgroundColor: cardColor,
          elevation: 0,
          selectedItemColor: AppColors.primaryDark,
          unselectedItemColor: subtextColor,
          selectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 11,
          ),
          unselectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 11,
          ),
          onTap: (index) {
            if (index == 0) {
              context.go('/kids-home');
            } else if (index == 1) {
              context.go('/shorts');
            } else if (index == 2) {
              context.go('/kids-home?tab=favorites');
            } else if (index == 3) {
              // Already on Parent Profile
            }
          },
          items: [
            BottomNavigationBarItem(
              icon: const Icon(Icons.home_rounded),
              label: tr.get('nav_home'),
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.bolt_rounded),
              label: tr.get('nav_shorts'),
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.favorite_rounded),
              label: tr.get('nav_favorites'),
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.lock_rounded),
              label: tr.get('nav_parent'),
            ),
          ],
        ),
      ),
    );
  }

  // --- Subscription Card ---
  Widget _buildSubscriptionCard({
    required BuildContext context,
    required WidgetRef ref,
    required SubscriptionState subState,
    required bool isDark,
    required Color cardColor,
    required Color textColor,
    required Color subtextColor,
    required Color dividerColor,
    required AppStrings tr,
  }) {
    final currentSub = subState.subscription;
    final hasActiveSub = currentSub?.hasActiveSubscription ?? false;

    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: hasActiveSub ? AppColors.primaryDark : const Color(0xFFFFB300),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: (hasActiveSub ? AppColors.primary : const Color(0xFFFFB300))
                .withValues(alpha: isDark ? 0.2 : 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: hasActiveSub
                        ? [AppColors.primary, AppColors.primaryDark]
                        : [const Color(0xFFFFB300), const Color(0xFFFF8F00)],
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  hasActiveSub ? Icons.verified_user_rounded : Icons.workspace_premium_rounded,
                  color: Colors.white,
                  size: 22,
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
                            hasActiveSub
                                ? tr.translatePlanName(currentSub!.planName)
                                : tr.get('family_pass'),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: hasActiveSub
                                  ? (isDark ? AppColors.primaryDarkContainer : AppColors.primaryLight)
                                  : const Color(0xFFFFB300).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              hasActiveSub ? tr.get('active_subscription') : tr.get('no_active_subscription'),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: hasActiveSub ? AppColors.primaryDark : const Color(0xFFFF8F00),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        hasActiveSub
                            ? '${currentSub?.daysRemaining ?? 0} ${tr.get('days_remaining')}'
                            : tr.get('subscription_required_desc'),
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
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: hasActiveSub
                    ? (isDark ? AppColors.primaryDarkBorder : AppColors.primaryLight)
                    : AppColors.primary,
                foregroundColor: hasActiveSub ? AppColors.primaryDark : AppColors.textPrimary,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: hasActiveSub
                      ? BorderSide(color: AppColors.primaryDark.withValues(alpha: 0.4))
                      : BorderSide.none,
                ),
              ),
              onPressed: () => SubscriptionModal.show(context),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    hasActiveSub ? Icons.autorenew_rounded : Icons.flash_on_rounded,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    hasActiveSub ? tr.get('renew_subscription') : tr.get('subscribe_now'),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Avatar Fallback ---
  Widget _buildAvatarFallback(String displayName, bool isDark) {
    return Center(
      child: Text(
        displayName.isNotEmpty ? displayName[0].toUpperCase() : 'P',
        style: TextStyle(
          fontSize: 34,
          fontWeight: FontWeight.w900,
          color: isDark ? AppColors.primary : AppColors.primaryDark,
        ),
      ),
    );
  }

  // --- Reusable Menu Item (Matching Screenshot UI with App Theme) ---
  Widget _buildProfileMenuItem({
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
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
        child: Row(
          children: [
            // Circular Icon Badge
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

            // Item Title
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

            // Trailing Content / Badge
            if (trailingBadge != null) ...[
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  margin: const EdgeInsets.only(right: 6),
                  decoration: BoxDecoration(
                    color: iconBgColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    trailingBadge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: iconColor,
                    ),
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

  // --- Reusable Info-Only List Item ---
  Widget _buildProfileInfoItem({
    required IconData icon,
    required String title,
    String? subtitle,
    String? value,
    Widget? trailingWidget,
    required Color iconBgColor,
    required Color iconColor,
    required Color textColor,
    required Color subtextColor,
    VoidCallback? onTap,
    Color? chevronColor,
  }) {
    final content = Padding(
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                    letterSpacing: -0.2,
                  ),
                ),
                if (subtitle != null && subtitle.trim().isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: subtextColor,
                      height: 1.25,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailingWidget != null) ...[
            const SizedBox(width: 8),
            Align(
              alignment: Alignment.centerRight,
              child: trailingWidget,
            ),
          ] else if (value != null && value.trim().isNotEmpty) ...[
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 130),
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
          if (onTap != null && chevronColor != null) ...[
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: chevronColor,
            ),
          ],
        ],
      ),
    );

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: content,
      );
    }
    return content;
  }

  // --- Modal Sheets & Popups ---

  // 1. Language Selector Popup (Dialog Popup Centered on Screen)
  void _showLanguageSelectorPopup(BuildContext context, WidgetRef ref) {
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
              title: tr.get('switch_to_english'),
              subtitle: tr.get('switch_to_english'),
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
              title: tr.get('switch_to_amharic'),
              subtitle: tr.get('amharic'),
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

  // 2. Child Profiles Management Sheet
  void _showChildProfilesSheet(BuildContext context, WidgetRef ref) {
    final tr = ref.read(appStringsProvider);
    final isDark = ref.read(themeModeProvider) == ThemeMode.dark;
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor = isDark ? const Color(0xFFB0B0B0) : AppColors.textSecondary;
    final borderColor = isDark ? const Color(0xFF2E2E2E) : AppColors.border;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Consumer(
          builder: (context, ref, child) {
            final parentState = ref.watch(parentProvider);

            return DraggableScrollableSheet(
              initialChildSize: 0.7,
              minChildSize: 0.4,
              maxChildSize: 0.92,
              expand: false,
              builder: (context, scrollController) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Drag Handle
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.grey[700] : Colors.grey[300],
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),

                      // Sheet Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            tr.get('child_profiles'),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: AppColors.textPrimary,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            ),
                            onPressed: () {
                              Navigator.pop(ctx);
                              AddChildFullScreen.show(
                                context,
                                onPickAvatarSheet: (c, r) => _showAvatarSelectionSheet(c, r),
                              );
                            },
                            icon: const Icon(Icons.add_rounded, size: 16),
                            label: Text(
                              tr.get('add_child'),
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Children List
                      Expanded(
                        child: parentState.isLoading
                            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                            : parentState.children.isEmpty
                                ? Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.child_care_rounded, size: 54, color: subtextColor),
                                        const SizedBox(height: 12),
                                        Text(
                                          tr.get('no_children_yet'),
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: textColor,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          tr.get('no_children_desc'),
                                          textAlign: TextAlign.center,
                                          style: TextStyle(fontSize: 12, color: subtextColor),
                                        ),
                                      ],
                                    ),
                                  )
                                : ListView.separated(
                                    controller: scrollController,
                                    itemCount: parentState.children.length,
                                    separatorBuilder: (context, index) => const SizedBox(height: 12),
                                    itemBuilder: (context, index) {
                                      final child = parentState.children[index];
                                      final ageColor = AppColors.getAgeBandColor(child.ageBand);

                                      return Container(
                                        padding: const EdgeInsets.all(14),
                                        decoration: BoxDecoration(
                                          color: isDark ? const Color(0xFF262626) : AppColors.surfaceSubtle,
                                          borderRadius: BorderRadius.circular(18),
                                          border: Border.all(color: borderColor),
                                        ),
                                        child: Row(
                                          children: [
                                            // Avatar
                                            GestureDetector(
                                              onTap: () {
                                                Navigator.pop(ctx);
                                                _showAvatarPickerSheet(
                                                  context,
                                                  ref,
                                                  isParent: false,
                                                  child: child,
                                                );
                                              },
                                              child: Stack(
                                                children: [
                                                  CircleAvatar(
                                                    radius: 24,
                                                    backgroundColor: ageColor.withValues(alpha: 0.2),
                                                    backgroundImage: (child.avatarUrl != null &&
                                                            child.avatarUrl!.isNotEmpty)
                                                        ? NetworkImage(ApiEndpoints.resolveUrl(child.avatarUrl!))
                                                        : null,
                                                    child: (child.avatarUrl == null || child.avatarUrl!.isEmpty)
                                                        ? Text(
                                                            child.nickname.isNotEmpty
                                                                ? child.nickname[0].toUpperCase()
                                                                : 'C',
                                                            style: TextStyle(
                                                              color: ageColor,
                                                              fontWeight: FontWeight.bold,
                                                              fontSize: 18,
                                                            ),
                                                          )
                                                        : null,
                                                  ),
                                                  Positioned(
                                                    bottom: 0,
                                                    right: 0,
                                                    child: Container(
                                                      padding: const EdgeInsets.all(3),
                                                      decoration: BoxDecoration(
                                                        color: ageColor,
                                                        shape: BoxShape.circle,
                                                      ),
                                                      child: const Icon(
                                                        Icons.edit_rounded,
                                                        size: 10,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 14),

                                            // Child Info
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    child.nickname,
                                                    style: TextStyle(
                                                      fontSize: 16,
                                                      fontWeight: FontWeight.w800,
                                                      color: textColor,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Wrap(
                                                    spacing: 6,
                                                    runSpacing: 4,
                                                    children: [
                                                      AgeBandBadge(ageBand: child.ageBand),
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(
                                                          horizontal: 6,
                                                          vertical: 2,
                                                        ),
                                                        decoration: BoxDecoration(
                                                          color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                                                          borderRadius: BorderRadius.circular(8),
                                                        ),
                                                        child: Row(
                                                          mainAxisSize: MainAxisSize.min,
                                                          children: [
                                                            Icon(Icons.timer_outlined, size: 12, color: subtextColor),
                                                            const SizedBox(width: 3),
                                                            Text(
                                                              (child.dailyLimitMin == null || child.dailyLimitMin == 0)
                                                                  ? tr.get('unlimited')
                                                                  : '${child.dailyLimitMin} ${tr.get('minutes_per_day')}',
                                                              style: TextStyle(
                                                                fontSize: 11,
                                                                fontWeight: FontWeight.w600,
                                                                color: subtextColor,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),

                                            // Switch & Watch
                                            IconButton(
                                              tooltip: tr.get('switch_and_watch'),
                                              icon: const Icon(
                                                Icons.play_circle_fill_rounded,
                                                color: AppColors.primary,
                                                size: 30,
                                              ),
                                              onPressed: () async {
                                                Navigator.pop(ctx);
                                                await ref.read(parentProvider.notifier).selectActiveChild(child);
                                                if (context.mounted) {
                                                  context.go('/kids-home');
                                                }
                                              },
                                            ),

                                            // Parental Controls & Limits
                                            IconButton(
                                              tooltip: tr.get('screen_time_and_controls'),
                                              icon: const Icon(
                                                Icons.tune_rounded,
                                                color: AppColors.secondary,
                                                size: 24,
                                              ),
                                              onPressed: () {
                                                Navigator.pop(ctx);
                                                _showChildControlsSheet(context, ref, child);
                                              },
                                            ),

                                            // Delete Child Profile
                                            IconButton(
                                              tooltip: tr.get('delete_profile'),
                                              icon: const Icon(
                                                Icons.delete_outline_rounded,
                                                color: AppColors.accent,
                                                size: 22,
                                              ),
                                              onPressed: () {
                                                Navigator.pop(ctx);
                                                _confirmDeleteChild(context, ref, child);
                                              },
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  // 2b. Child Parental Controls Sheet
  void _showChildControlsSheet(BuildContext context, WidgetRef ref, ChildProfileModel child) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ChildControlsModal(child: child),
    );
  }

  // Account Info Detail Sheet (every detail of the parent account)
  void _showAccountInfoSheet(BuildContext context, WidgetRef ref) {
    final tr = ref.read(appStringsProvider);
    final authState = ref.read(authProvider);
    final parentState = ref.read(parentProvider);
    final subState = ref.read(subscriptionProvider);
    final user = authState.user;
    final currentSub = subState.subscription;
    final hasActiveSub = currentSub?.hasActiveSubscription ?? false;

    final isDark = ref.read(themeModeProvider) == ThemeMode.dark;
    final sheetBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor = isDark ? const Color(0xFF9CA3AF) : AppColors.textSecondary;
    final dividerColor = isDark ? const Color(0xFF2E2E2E) : AppColors.border;
    final iconBgColor = isDark ? const Color(0xFF262626) : AppColors.surfaceSubtle;
    final iconColor = isDark ? AppColors.primary : AppColors.primaryDark;
    final chevronColor = isDark
        ? const Color(0xFF6B7280)
        : AppColors.textSecondary.withValues(alpha: 0.6);

    final fullName = (user?.fullName != null && user!.fullName!.trim().isNotEmpty)
        ? user.fullName!.trim()
        : tr.get('parent_account');
    final phone = (user?.phone != null && user!.phone!.trim().isNotEmpty)
        ? user.phone!.trim()
        : tr.get('not_provided');
    final email = (user?.email != null && user!.email.trim().isNotEmpty)
        ? user.email.trim()
        : tr.get('not_provided');
    final childrenSummary = parentState.children.isEmpty
        ? '0'
        : '${parentState.children.length} (${parentState.children.map((c) => c.nickname).join(', ')})';

    showModalBottomSheet(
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
                          color: textColor,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: textColor),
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
                      icon: Icons.person_outline_rounded,
                      title: tr.get('full_name_label'),
                      value: fullName,
                      iconBgColor: iconBgColor,
                      iconColor: iconColor,
                      textColor: textColor,
                      subtextColor: subtextColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildProfileInfoItem(
                      icon: Icons.phone_outlined,
                      title: tr.get('phone_number_label'),
                      value: phone,
                      iconBgColor: iconBgColor,
                      iconColor: iconColor,
                      textColor: textColor,
                      subtextColor: subtextColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildProfileInfoItem(
                      icon: Icons.email_outlined,
                      title: tr.get('registered_email'),
                      value: email,
                      iconBgColor: iconBgColor,
                      iconColor: iconColor,
                      textColor: textColor,
                      subtextColor: subtextColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildProfileInfoItem(
                      icon: Icons.badge_outlined,
                      title: tr.get('account_role'),
                      value: tr.get('parent_guardian'),
                      iconBgColor: iconBgColor,
                      iconColor: iconColor,
                      textColor: textColor,
                      subtextColor: subtextColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildProfileInfoItem(
                      icon: Icons.verified_rounded,
                      title: tr.get('account_status'),
                      value: hasActiveSub
                          ? tr.get('plan_days_short', {
                              'plan': tr.translatePlanName(currentSub?.planName),
                              'days': '${currentSub?.daysRemaining ?? 0}',
                            })
                          : tr.get('subscription_inactive_short'),
                      iconBgColor: hasActiveSub
                          ? (isDark ? AppColors.primaryDarkContainer : AppColors.primaryLight)
                          : (isDark ? const Color(0xFF332211) : const Color(0xFFFFF3E0)),
                      iconColor: hasActiveSub ? AppColors.primaryDark : const Color(0xFFE65100),
                      textColor: textColor,
                      subtextColor: subtextColor,
                      onTap: () {
                        Navigator.pop(ctx);
                        SubscriptionModal.show(context);
                      },
                      chevronColor: chevronColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildProfileInfoItem(
                      icon: Icons.child_care_rounded,
                      title: tr.get('child_profiles'),
                      value: childrenSummary,
                      iconBgColor: iconBgColor,
                      iconColor: iconColor,
                      textColor: textColor,
                      subtextColor: subtextColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildProfileInfoItem(
                      icon: Icons.language_rounded,
                      title: tr.get('preferred_language'),
                      value: tr.get('current_language_label'),
                      iconBgColor: iconBgColor,
                      iconColor: iconColor,
                      textColor: textColor,
                      subtextColor: subtextColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildProfileInfoItem(
                      icon: Icons.verified_user_outlined,
                      title: tr.get('content_safeguards'),
                      subtitle: tr.get('ad_free_curated'),
                      iconBgColor: iconBgColor,
                      iconColor: iconColor,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      onTap: () => _showSafetyStandardsSheet(context, ref),
                      chevronColor: chevronColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildProfileInfoItem(
                      icon: Icons.shield_outlined,
                      title: tr.get('privacy_compliance'),
                      subtitle: tr.get('child_safe_certified'),
                      iconBgColor: iconBgColor,
                      iconColor: iconColor,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      onTap: () => _showSafetyStandardsSheet(context, ref),
                      chevronColor: chevronColor,
                    ),
                    Divider(height: 1, thickness: 1, color: dividerColor),
                    _buildProfileInfoItem(
                      icon: Icons.calendar_today_outlined,
                      title: tr.get('member_since'),
                      value: tr.get('member_since_value'),
                      iconBgColor: iconBgColor,
                      iconColor: iconColor,
                      textColor: textColor,
                      subtextColor: subtextColor,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 4. Safety Standards Sheet
  void _showSafetyStandardsSheet(BuildContext context, WidgetRef ref) {
    final tr = ref.read(appStringsProvider);
    final isDark = ref.read(themeModeProvider) == ThemeMode.dark;
    final sheetBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor = isDark ? const Color(0xFF9CA3AF) : AppColors.textSecondary;

    showModalBottomSheet(
      context: context,
      backgroundColor: sheetBg,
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
                      color: AppColors.primaryDark.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.verified_user_rounded, color: AppColors.primaryDark, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      tr.get('safety_safeguards_active'),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: textColor),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                tr.get('safety_bullets'),
                style: TextStyle(
                  fontSize: 13,
                  color: subtextColor,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: const Color(0xFF191D17),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  tr.get('close'),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 5. Confirm Logout Dialog
  void _confirmLogout(BuildContext context, WidgetRef ref) {
    final tr = ref.read(appStringsProvider);
    final isDark = ref.read(themeModeProvider) == ThemeMode.dark;
    final dialogBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor = isDark ? const Color(0xFFB0B0B0) : AppColors.textSecondary;
    final borderColor = isDark ? const Color(0xFF2E2E2E) : AppColors.border;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: dialogBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: borderColor, width: 1),
        ),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
        actionsPadding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF381A1A) : AppColors.accent.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.power_settings_new_rounded, color: AppColors.accent, size: 20),
            ),
            const SizedBox(width: 12),
            Text(
              tr.get('log_out'),
              style: GoogleFonts.outfit(fontWeight: FontWeight.w800, fontSize: 18, color: textColor),
            ),
          ],
        ),
        content: Text(
          tr.get('logout_confirm_msg'),
          style: GoogleFonts.outfit(fontSize: 14, color: subtextColor, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr.get('cancel'), style: GoogleFonts.outfit(fontWeight: FontWeight.w700, color: subtextColor)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await ref.read(authProvider.notifier).logout();
              if (context.mounted) {
                context.go('/login');
              }
            },
            child: Text(tr.get('log_out'), style: GoogleFonts.outfit(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  // 6. Delete Child confirmation
  Future<void> _confirmDeleteChild(
    BuildContext context,
    WidgetRef ref,
    ChildProfileModel child,
  ) async {
    final pin = await _askForPin(context, ref);
    if (pin != null && pin.isNotEmpty) {
      await ref.read(parentProvider.notifier).deleteChild(child.id, pin);
    }
  }

  Future<String?> _askForPin(BuildContext context, WidgetRef ref) async {
    final tr = ref.read(appStringsProvider);
    final controller = TextEditingController();
    final isDark = ref.read(themeModeProvider) == ThemeMode.dark;
    final dialogBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor = isDark ? const Color(0xFFB0B0B0) : AppColors.textSecondary;
    final borderColor = isDark ? const Color(0xFF2E2E2E) : AppColors.border;
    final inputBg = isDark ? const Color(0xFF2A2A2A) : AppColors.surfaceSubtle;

    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: dialogBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: borderColor, width: 1),
        ),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
        actionsPadding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
        title: Text(
          tr.get('enter_pin_to_delete'),
          style: GoogleFonts.outfit(fontWeight: FontWeight.w800, fontSize: 18, color: textColor),
        ),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          maxLength: 4,
          obscureText: true,
          style: GoogleFonts.outfit(color: textColor, fontWeight: FontWeight.bold),
          decoration: InputDecoration(
            filled: true,
            fillColor: inputBg,
            hintText: tr.get('pin_4_digit_hint'),
            hintStyle: GoogleFonts.outfit(color: subtextColor.withValues(alpha: 0.5)),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: borderColor)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: borderColor)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.primary, width: 2)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: Text(tr.get('cancel'), style: GoogleFonts.outfit(fontWeight: FontWeight.w700, color: subtextColor)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: Text(tr.get('delete'), style: GoogleFonts.outfit(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  // 7. Avatar Selection & Upload Sheets
  Future<void> _showAvatarPickerSheet(
    BuildContext context,
    WidgetRef ref, {
    required bool isParent,
    ChildProfileModel? child,
  }) async {
    final picker = ImagePicker();
    final tr = ref.read(appStringsProvider);
    final isDark = ref.read(themeModeProvider) == ThemeMode.dark;
    final sheetBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor = isDark ? const Color(0xFFB0B0B0) : AppColors.textSecondary;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isParent
                        ? tr.get('upload_parent_avatar')
                        : tr.get('update_child_avatar', {
                            'name': child?.nickname ?? tr.get('child_default_label'),
                          }),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: textColor),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Option 1: Gallery Photo Upload
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.photo_library_rounded, color: AppColors.primaryDark),
                ),
                title: Text(
                  tr.get('choose_from_gallery'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                subtitle: Text(tr.get('upload_photo_device_desc'), style: const TextStyle(fontSize: 12)),
                onTap: () async {
                  Navigator.pop(ctx);
                  try {
                    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
                    if (picked != null) {
                      final bytes = await picked.readAsBytes();
                      final base64Img = 'data:image/jpeg;base64,${base64Encode(bytes)}';
                      final url = await ref.read(parentProvider.notifier).uploadAvatar(
                        avatarData: base64Img,
                        contentType: 'image/jpeg',
                        childId: isParent ? null : child?.id,
                      );
                      if (isParent && url != null) {
                        ref.read(authProvider.notifier).updateAvatarUrl(url);
                      }
                      if (context.mounted) {
                        AppToast.showSuccess(context, tr.get('avatar_uploaded_success'));
                      }
                    }
                  } catch (e) {
                    if (context.mounted) {
                      AppToast.showError(context, ApiException.extractMessage(e));
                    }
                  }
                },
              ),

              // Option 2: Camera Photo
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.camera_alt_rounded, color: Colors.blue),
                ),
                title: Text(
                  tr.get('take_photo'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                subtitle: Text(tr.get('snap_picture_camera_desc'), style: const TextStyle(fontSize: 12)),
                onTap: () async {
                  Navigator.pop(ctx);
                  try {
                    final picked = await picker.pickImage(source: ImageSource.camera, imageQuality: 85);
                    if (picked != null) {
                      final bytes = await picked.readAsBytes();
                      final base64Img = 'data:image/jpeg;base64,${base64Encode(bytes)}';
                      final url = await ref.read(parentProvider.notifier).uploadAvatar(
                        avatarData: base64Img,
                        contentType: 'image/jpeg',
                        childId: isParent ? null : child?.id,
                      );
                      if (isParent && url != null) {
                        ref.read(authProvider.notifier).updateAvatarUrl(url);
                      }
                      if (context.mounted) {
                        AppToast.showSuccess(context, tr.get('avatar_uploaded_success'));
                      }
                    }
                  } catch (e) {
                    if (context.mounted) {
                      AppToast.showError(context, ApiException.extractMessage(e));
                    }
                  }
                },
              ),

              const Divider(height: 20),
              Row(
                children: [
                  const Icon(Icons.stars_rounded, size: 16, color: AppColors.primaryDark),
                  const SizedBox(width: 8),
                  Text(
                    tr.get('ethiopian_heroes'),
                    style: GoogleFonts.outfit(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: textColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              Wrap(
                spacing: 12,
                runSpacing: 14,
                alignment: WrapAlignment.center,
                children: EthiopianHeroes.all.map((hero) {
                  return _heroAvatarTile(
                    hero: hero,
                    tr: tr,
                    textColor: textColor,
                    subtextColor: subtextColor,
                    onTap: (preset) => _savePresetAvatar(
                      context,
                      ref,
                      isParent,
                      child?.id,
                      preset,
                      ctx,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _savePresetAvatar(
    BuildContext context,
    WidgetRef ref,
    bool isParent,
    String? childId,
    String url,
    BuildContext bottomSheetCtx,
  ) async {
    final tr = ref.read(appStringsProvider);
    Navigator.pop(bottomSheetCtx);
    final savedUrl = await ref.read(parentProvider.notifier).uploadAvatar(
      avatarData: url,
      childId: isParent ? null : childId,
    );
    if (isParent && savedUrl != null) {
      ref.read(authProvider.notifier).updateAvatarUrl(savedUrl);
    }
    if (context.mounted) {
      AppToast.showSuccess(context, tr.get('avatar_uploaded_success'));
    }
  }

  Future<String?> _showAvatarSelectionSheet(BuildContext context, WidgetRef ref) async {
    final picker = ImagePicker();
    final tr = ref.read(appStringsProvider);
    String? selectedUrl;

    final isDark = ref.read(themeModeProvider) == ThemeMode.dark;
    final sheetBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor = isDark ? const Color(0xFFB0B0B0) : AppColors.textSecondary;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: sheetBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      tr.get('select_avatar'),
                      style: GoogleFonts.outfit(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: textColor),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.primaryDarkContainer : AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.photo_library_rounded, color: AppColors.primaryDark),
                  ),
                  title: Text(
                    tr.get('from_gallery'),
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14, color: textColor),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    try {
                      final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
                      if (picked != null) {
                        final bytes = await picked.readAsBytes();
                        final base64Img = 'data:image/jpeg;base64,${base64Encode(bytes)}';
                        final uploadedUrl = await ref.read(parentProvider.notifier).uploadAvatar(
                          avatarData: base64Img,
                          contentType: 'image/jpeg',
                        );
                        selectedUrl = uploadedUrl;
                      }
                    } catch (_) {}
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.blue.withValues(alpha: isDark ? 0.2 : 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.camera_alt_rounded, color: Colors.blue),
                  ),
                  title: Text(
                    tr.get('take_photo'),
                    style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 14, color: textColor),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    try {
                      final picked = await picker.pickImage(source: ImageSource.camera, imageQuality: 85);
                      if (picked != null) {
                        final bytes = await picked.readAsBytes();
                        final base64Img = 'data:image/jpeg;base64,${base64Encode(bytes)}';
                        final uploadedUrl = await ref.read(parentProvider.notifier).uploadAvatar(
                          avatarData: base64Img,
                          contentType: 'image/jpeg',
                        );
                        selectedUrl = uploadedUrl;
                      }
                    } catch (_) {}
                  },
                ),
                const Divider(height: 20),
                Row(
                  children: [
                    const Icon(Icons.stars_rounded, size: 16, color: AppColors.primaryDark),
                    const SizedBox(width: 8),
                    Text(
                      tr.get('ethiopian_heroes'),
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: textColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 14,
                  alignment: WrapAlignment.center,
                  children: EthiopianHeroes.all.map((hero) {
                    return _heroAvatarTile(
                      hero: hero,
                      tr: tr,
                      textColor: textColor,
                      subtextColor: subtextColor,
                      onTap: (u) {
                        selectedUrl = u;
                        Navigator.pop(ctx);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );

    return selectedUrl;
  }

  Widget _heroAvatarTile({
    required EthiopianHero hero,
    required AppStrings tr,
    required Color textColor,
    required Color subtextColor,
    required void Function(String url) onTap,
  }) {
    return GestureDetector(
      onTap: () => onTap(hero.avatarUrl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: hero.badgeColor,
                width: 2,
              ),
            ),
            child: CircleAvatar(
              radius: 26,
              backgroundColor: hero.badgeColor.withValues(alpha: 0.15),
              backgroundImage: NetworkImage(hero.avatarUrl),
            ),
          ),
          const SizedBox(height: 5),
          SizedBox(
            width: 68,
            child: Text(
              hero.localizedName(tr),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
          ),
          SizedBox(
            width: 68,
            child: Text(
              hero.localizedTitle(tr),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                fontSize: 9,
                fontWeight: FontWeight.w500,
                color: subtextColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
