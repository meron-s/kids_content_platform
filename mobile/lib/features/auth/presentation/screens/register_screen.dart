import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/constants/ethiopian_heroes.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/kid_button.dart';
import '../../../../core/widgets/language_toggle_button.dart';
import '../../../parent/presentation/providers/parent_provider.dart';
import '../../../subscription/presentation/providers/subscription_provider.dart';
import '../../../creator/presentation/widgets/creator_payout_fields.dart';
import '../providers/auth_provider.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  final int initialRoleIndex;
  const RegisterScreen({super.key, this.initialRoleIndex = 0});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  // 0 = Parent, 1 = Creator
  late int _selectedRoleIndex;

  @override
  void initState() {
    super.initState();
    _selectedRoleIndex = widget.initialRoleIndex;
  }

  // Simplified Parent registration controllers
  final _fullNameController = TextEditingController();
  final _parentPhoneController = TextEditingController();
  final _parentPasswordController = TextEditingController();

  // Single initial Child setup (unlimited screen time by default, no language selection)
  final _childNicknameController = TextEditingController();
  String _selectedAgeBand = 'PRESCHOOL';
  String _selectedHeroId = 'menelik';

  // Creator form controllers
  final _displayNameController = TextEditingController();
  final _creatorEmailController = TextEditingController();
  final _creatorPhoneController = TextEditingController();
  final _creatorPasswordController = TextEditingController();
  final _bioController = TextEditingController();
  String _selectedPaymentPref = 'TELEBIRR';
  final _paymentAccountController = TextEditingController();
  final _paymentPhoneController = TextEditingController();
  final _telebirrNameController = TextEditingController();
  final _cbeNameController = TextEditingController();
  bool _creatorTermsAgreed = true;
  /* National ID KYC flow commented out — creators are verified by default
  static const String _kycDocumentType = 'NATIONAL_ID';
  String? _kycMediaBase64;
  String? _kycFileName;
  */

  bool _obscurePassword = true;

  @override
  void dispose() {
    _fullNameController.dispose();
    _parentPhoneController.dispose();
    _parentPasswordController.dispose();
    _childNicknameController.dispose();

    _displayNameController.dispose();
    _creatorEmailController.dispose();
    _creatorPhoneController.dispose();
    _creatorPasswordController.dispose();
    _bioController.dispose();
    _paymentAccountController.dispose();
    _paymentPhoneController.dispose();
    _telebirrNameController.dispose();
    _cbeNameController.dispose();
    super.dispose();
  }

  void _switchRole(int index) {
    if (_selectedRoleIndex != index) {
      setState(() => _selectedRoleIndex = index);
      _formKey.currentState?.reset();
    }
  }

  Future<void> _submitRegistration() async {
    if (!_formKey.currentState!.validate()) return;

    final tr = ref.read(appStringsProvider);

    if (_selectedRoleIndex == 1 && !_creatorTermsAgreed) {
      AppToast.showError(context, tr.get('creator_terms_agree'));
      return;
    }

    final authNotifier = ref.read(authProvider.notifier);
    final router = GoRouter.of(context);
    authNotifier.clearError();

    if (_selectedRoleIndex == 0) {
      final phoneText = _parentPhoneController.text.trim();
      final passwordText = _parentPasswordController.text.trim();
      final selectedHero = EthiopianHeroes.all.firstWhere(
        (h) => h.id == _selectedHeroId,
        orElse: () => EthiopianHeroes.all.first,
      );

      final success = await authNotifier.registerParent(
        fullName: _fullNameController.text.trim(),
        phone: phoneText,
        password: passwordText,
        parentPin: passwordText,
        childNickname: _childNicknameController.text.trim(),
        childAvatarUrl: selectedHero.avatarUrl,
        childAgeBand: _selectedAgeBand,
        dailyLimitMin: null,
      );

      if (!mounted) return;
      if (success) {
        final parentNotifier = ref.read(parentProvider.notifier);
        final children = ref.read(parentProvider).children;
        if (children.length == 1) {
          await parentNotifier.selectActiveChild(children.first);
        }
        if (!mounted) return;
        AppToast.showSuccess(context, tr.get('registration_success'));
        final hasActiveSub = ref
            .read(subscriptionProvider)
            .hasActiveSubscription;
        if (!hasActiveSub) {
          router.go('/subscription-pay');
        } else if (children.length <= 1) {
          router.go('/kids-home');
        } else {
          router.go('/select-child');
        }
      } else {
        final err = ref.read(authProvider).errorMessage;
        AppToast.showError(
          context,
          err != null && err.isNotEmpty ? err : tr.get('registration_failed'),
        );
      }
    } else {
      final success = await authNotifier.registerCreator(
        displayName: _displayNameController.text.trim(),
        email: _creatorEmailController.text.trim(),
        phone: _creatorPhoneController.text.trim().isNotEmpty
            ? _creatorPhoneController.text.trim()
            : null,
        password: _creatorPasswordController.text.trim(),
        bio: _bioController.text.trim().isNotEmpty
            ? _bioController.text.trim()
            : null,
        paymentPref: _selectedPaymentPref,
        paymentAccount: _paymentAccountController.text.trim().isNotEmpty
            ? _paymentAccountController.text.trim()
            : null,
        paymentPhone: _paymentPhoneController.text.trim().isNotEmpty
            ? _paymentPhoneController.text.trim()
            : null,
        paymentName: _selectedPaymentPref == 'CBE_BIRR'
            ? (_cbeNameController.text.trim().isNotEmpty
                  ? _cbeNameController.text.trim()
                  : (_telebirrNameController.text.trim().isNotEmpty
                        ? _telebirrNameController.text.trim()
                        : null))
            : (_telebirrNameController.text.trim().isNotEmpty
                  ? _telebirrNameController.text.trim()
                  : (_cbeNameController.text.trim().isNotEmpty
                        ? _cbeNameController.text.trim()
                        : null)),
        telebirrAccountName: _telebirrNameController.text.trim().isNotEmpty
            ? _telebirrNameController.text.trim()
            : null,
        cbeAccountName: _cbeNameController.text.trim().isNotEmpty
            ? _cbeNameController.text.trim()
            : null,
        // National ID KYC upload commented out; creators verified by default
      );

      if (!mounted) return;
      if (success) {
        AppToast.showSuccess(context, tr.get('registration_success'));
        router.go('/creator-studio');
      } else {
        final err = ref.read(authProvider).errorMessage;
        AppToast.showError(
          context,
          err != null && err.isNotEmpty ? err : tr.get('registration_failed'),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tr = ref.watch(appStringsProvider);

    final cardBg = theme.cardColor;
    final textColor = theme.colorScheme.onSurface;
    final subtextColor = textColor.withValues(alpha: 0.65);
    final borderColor = isDark ? Colors.white12 : AppColors.border;
    final inputFill = isDark
        ? const Color(0xFF1C2A35)
        : const Color(0xFFF3F8FA);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Clean Top Header
              Container(
                height: 196,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: _selectedRoleIndex == 0
                        ? [
                            isDark
                                ? const Color(0xFF163349)
                                : const Color(0xFFDFF5FC),
                            isDark
                                ? const Color(0xFF172532)
                                : const Color(0xFFF7FAFC),
                          ]
                        : [
                            isDark
                                ? const Color(0xFF302449)
                                : const Color(0xFFF0E9FF),
                            isDark
                                ? const Color(0xFF202238)
                                : const Color(0xFFF7FAFC),
                          ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      right: -24,
                      bottom: -38,
                      child: Container(
                        width: 150,
                        height: 150,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color:
                              (_selectedRoleIndex == 0
                                      ? AppColors.secondary
                                      : AppColors.preTeen)
                                  .withValues(alpha: isDark ? 0.16 : 0.12),
                        ),
                      ),
                    ),
                    Positioned(
                      left: -42,
                      top: -54,
                      child: Container(
                        width: 132,
                        height: 132,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primary.withValues(
                            alpha: isDark ? 0.14 : 0.10,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 10,
                      left: 12,
                      child: Container(
                        decoration: BoxDecoration(
                          color: isDark ? Colors.black45 : Colors.white70,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          icon: Icon(
                            Icons.arrow_back_rounded,
                            color: textColor,
                          ),
                          onPressed: () => context.canPop()
                              ? context.pop()
                              : context.go('/login'),
                          tooltip: tr.get('back'),
                        ),
                      ),
                    ),
                    const Positioned(
                      top: 12,
                      right: 16,
                      child: LanguageToggleButton(),
                    ),
                    Center(
                      child: Container(
                        width: 98,
                        height: 98,
                        decoration: BoxDecoration(
                          color:
                              (_selectedRoleIndex == 0
                                      ? AppColors.primary
                                      : Colors.blueAccent)
                                  .withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _selectedRoleIndex == 0
                              ? Icons.family_restroom_rounded
                              : Icons.movie_filter_rounded,
                          size: 48,
                          color: _selectedRoleIndex == 0
                              ? AppColors.primaryDark
                              : (isDark
                                    ? Colors.lightBlueAccent
                                    : Colors.blue.shade800),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Main Form Card
              Container(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 30),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(36),
                  ),
                  border: Border.all(
                    color: isDark ? Colors.white10 : Colors.white,
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.35 : 0.05,
                      ),
                      blurRadius: 16,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Role Switcher
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF262626)
                              : AppColors.background,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _switchRole(0),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _selectedRoleIndex == 0
                                        ? AppColors.primary
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Center(
                                    child: Text(
                                      tr.get('family_streaming'),
                                      style: GoogleFonts.outfit(
                                        color: _selectedRoleIndex == 0
                                            ? AppColors.textPrimary
                                            : subtextColor,
                                        fontWeight: _selectedRoleIndex == 0
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _switchRole(1),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _selectedRoleIndex == 1
                                        ? AppColors.primary
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Center(
                                    child: Text(
                                      tr.get('creator_studio'),
                                      style: GoogleFonts.outfit(
                                        color: _selectedRoleIndex == 1
                                            ? AppColors.textPrimary
                                            : subtextColor,
                                        fontWeight: _selectedRoleIndex == 1
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      Text(
                        _selectedRoleIndex == 0
                            ? tr.get('create_parent_account')
                            : tr.get('creator_registration'),
                        textAlign: TextAlign.center,
                        style: GoogleFonts.outfit(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 18),

                      if (authState.errorMessage != null &&
                          authState.errorMessage!.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.red.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            authState.errorMessage!,
                            style: GoogleFonts.outfit(
                              color: Colors.redAccent,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      if (_selectedRoleIndex == 0) ...[
                        // Parent Details (Only Full Name, Phone Number, 4-Digit Password)
                        _buildSectionContainer(
                          isDark: isDark,
                          borderColor: borderColor,
                          icon: Icons.person_rounded,
                          title: tr.get('parent_account'),
                          textColor: textColor,
                          children: [
                            _buildTextField(
                              controller: _fullNameController,
                              labelText: tr.get('parent_full_name'),
                              hintText: tr.get('parent_full_name_hint'),
                              icon: Icons.badge_rounded,
                              isDark: isDark,
                              inputFill: inputFill,
                              textColor: textColor,
                              validator: (v) {
                                if (v == null || v.trim().length < 2) {
                                  return tr.get('enter_full_name_error');
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            _buildTextField(
                              controller: _parentPhoneController,
                              labelText: tr.get('phone_number'),
                              hintText: tr.get('phone_number_hint'),
                              icon: Icons.phone_iphone_rounded,
                              keyboardType: TextInputType.phone,
                              isDark: isDark,
                              inputFill: inputFill,
                              textColor: textColor,
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) {
                                  return tr.get('enter_phone_error');
                                }
                                final digits = v.replaceAll(RegExp(r'\D'), '');
                                if (digits.length < 9) {
                                  return tr.get('invalid_phone_error');
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            _buildTextField(
                              fieldKey: const ValueKey('parent_password_field'),
                              controller: _parentPasswordController,
                              labelText: tr.get('four_digit_password'),
                              hintText: tr.get('enter_four_digit_password'),
                              icon: Icons.lock_outline_rounded,
                              keyboardType: TextInputType.number,
                              maxLength: 4,
                              obscureText: _obscurePassword,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              isDark: isDark,
                              inputFill: inputFill,
                              textColor: textColor,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_off_rounded
                                      : Icons.visibility_rounded,
                                  color: subtextColor,
                                ),
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                              ),
                              validator: (v) {
                                if (v == null ||
                                    !RegExp(r'^\d{4}$').hasMatch(v.trim())) {
                                  return tr.get('password_must_be_4_digits');
                                }
                                return null;
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Single Initial Child Profile (no screen-time limit, no language picker)
                        _buildSectionContainer(
                          isDark: isDark,
                          borderColor: borderColor,
                          icon: Icons.child_care_rounded,
                          title: tr.get('first_child_profile'),
                          textColor: textColor,
                          children: [
                            _buildTextField(
                              controller: _childNicknameController,
                              labelText: tr.get('child_nickname'),
                              hintText: tr.get('child_nickname_hint'),
                              icon: Icons.face_rounded,
                              isDark: isDark,
                              inputFill: inputFill,
                              textColor: textColor,
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) {
                                  return tr.get('enter_child_name_error');
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 16),
                            Text(
                              tr.get('choose_hero_avatar'),
                              style: GoogleFonts.outfit(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: textColor,
                              ),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              height: 98,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: EthiopianHeroes.all.length,
                                separatorBuilder: (context, index) =>
                                    const SizedBox(width: 10),
                                itemBuilder: (context, index) {
                                  final hero = EthiopianHeroes.all[index];
                                  final isSelected = _selectedHeroId == hero.id;
                                  return GestureDetector(
                                    onTap: () => setState(
                                      () => _selectedHeroId = hero.id,
                                    ),
                                    child: Container(
                                      width: 80,
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? AppColors.primary.withValues(
                                                alpha: 0.18,
                                              )
                                            : (isDark
                                                  ? const Color(0xFF202020)
                                                  : Colors.white),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: isSelected
                                              ? AppColors.primary
                                              : borderColor,
                                          width: isSelected ? 2 : 1,
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Stack(
                                            alignment: Alignment.center,
                                            children: [
                                              ClipOval(
                                                child: Container(
                                                  width: 44,
                                                  height: 44,
                                                  color: hero.badgeColor
                                                      .withValues(alpha: 0.18),
                                                  child: Image.network(
                                                    hero.avatarUrl,
                                                    fit: BoxFit.cover,
                                                    errorBuilder: (_, _, _) =>
                                                        Icon(
                                                          Icons.face_rounded,
                                                          color:
                                                              hero.badgeColor,
                                                          size: 26,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                              if (isSelected)
                                                Positioned(
                                                  bottom: 0,
                                                  right: 0,
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.all(2),
                                                    decoration:
                                                        const BoxDecoration(
                                                          color: AppColors
                                                              .primaryDark,
                                                          shape:
                                                              BoxShape.circle,
                                                        ),
                                                    child: const Icon(
                                                      Icons.check,
                                                      size: 11,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            hero.localizedName(tr),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            textAlign: TextAlign.center,
                                            style: GoogleFonts.outfit(
                                              fontSize: 10.5,
                                              fontWeight: isSelected
                                                  ? FontWeight.bold
                                                  : FontWeight.w600,
                                              color: isSelected
                                                  ? AppColors.primaryDark
                                                  : textColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              tr.get('select_age_category'),
                              style: GoogleFonts.outfit(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: textColor,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _buildAgeChip(
                                  'TODDLER',
                                  tr.getAgeBandDisplay('TODDLER'),
                                  AppColors.toddler,
                                  isDark,
                                ),
                                _buildAgeChip(
                                  'PRESCHOOL',
                                  tr.getAgeBandDisplay('PRESCHOOL'),
                                  AppColors.preschool,
                                  isDark,
                                ),
                                _buildAgeChip(
                                  'SCHOOL_AGE',
                                  tr.getAgeBandDisplay('SCHOOL_AGE'),
                                  AppColors.schoolAge,
                                  isDark,
                                ),
                                _buildAgeChip(
                                  'PRE_TEEN',
                                  tr.getAgeBandDisplay('PRE_TEEN'),
                                  AppColors.preTeen,
                                  isDark,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ] else ...[
                        // Creator Registration Flow
                        _buildSectionContainer(
                          isDark: isDark,
                          borderColor: borderColor,
                          icon: Icons.storefront_rounded,
                          title: tr.get('studio_or_channel_name'),
                          textColor: textColor,
                          children: [
                            _buildTextField(
                              controller: _displayNameController,
                              labelText: tr.get('studio_or_channel_name'),
                              hintText: tr.get('channel_name'),
                              icon: Icons.smart_display_rounded,
                              isDark: isDark,
                              inputFill: inputFill,
                              textColor: textColor,
                              validator: (v) {
                                if (v == null || v.trim().length < 2) {
                                  return tr.get('enter_full_name_error');
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            _buildTextField(
                              fieldKey: const ValueKey('creator_email_field'),
                              controller: _creatorEmailController,
                              labelText: tr.get('email'),
                              hintText: tr.get('email'),
                              icon: Icons.email_rounded,
                              keyboardType: TextInputType.emailAddress,
                              isDark: isDark,
                              inputFill: inputFill,
                              textColor: textColor,
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) {
                                  return tr.get('business_email_required');
                                }
                                if (!RegExp(
                                  r'^[^@]+@[^@]+\.[^@]+',
                                ).hasMatch(v.trim())) {
                                  return tr.get('invalid_email_format');
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            _buildTextField(
                              controller: _creatorPhoneController,
                              labelText: tr.get('phone_number'),
                              hintText: tr.get('phone_number_hint'),
                              icon: Icons.phone_rounded,
                              keyboardType: TextInputType.phone,
                              isDark: isDark,
                              inputFill: inputFill,
                              textColor: textColor,
                            ),
                            const SizedBox(height: 12),
                            _buildTextField(
                              controller: _bioController,
                              labelText: tr.get('creator_bio_desc'),
                              hintText: tr.get('bio_label'),
                              icon: Icons.description_rounded,
                              maxLines: 2,
                              isDark: isDark,
                              inputFill: inputFill,
                              textColor: textColor,
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _buildSectionContainer(
                          isDark: isDark,
                          borderColor: borderColor,
                          icon: Icons.security_rounded,
                          title: tr.get('creator_password'),
                          textColor: textColor,
                          children: [
                            _buildTextField(
                              fieldKey: const ValueKey(
                                'creator_password_field',
                              ),
                              controller: _creatorPasswordController,
                              labelText: tr.get('four_digit_password'),
                              hintText: tr.get('enter_four_digit_password'),
                              icon: Icons.lock_rounded,
                              keyboardType: TextInputType.number,
                              maxLength: 4,
                              obscureText: _obscurePassword,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              isDark: isDark,
                              inputFill: inputFill,
                              textColor: textColor,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_off_rounded
                                      : Icons.visibility_rounded,
                                  color: subtextColor,
                                ),
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) {
                                  return tr.get('enter_password_error');
                                }
                                if (!RegExp(r'^\d{4}$').hasMatch(v.trim())) {
                                  return tr.get('password_must_be_4_digits');
                                }
                                return null;
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _buildSectionContainer(
                          isDark: isDark,
                          borderColor: borderColor,
                          icon: Icons.monetization_on_rounded,
                          title: tr.get('payout_configuration'),
                          textColor: textColor,
                          children: [
                            CreatorPayoutFields(
                              tr: tr,
                              selectedMethod: _selectedPaymentPref,
                              onMethodChanged: (v) =>
                                  setState(() => _selectedPaymentPref = v),
                              telebirrController: _paymentPhoneController,
                              telebirrHolderController: _telebirrNameController,
                              cbeController: _paymentAccountController,
                              cbeHolderController: _cbeNameController,
                              isDark: isDark,
                              cardBg: isDark
                                  ? const Color(0xFF242424)
                                  : const Color(0xFFF9FBF6),
                              inputFill: inputFill,
                              borderColor: borderColor,
                              textColor: textColor,
                              subtextColor: subtextColor,
                            ),
                            /* National ID KYC upload flow commented out
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Icon(Icons.badge_outlined, size: 18, color: AppColors.primaryDark),
                                const SizedBox(width: 8),
                                Text(
                                  tr.get('national_id'),
                                  style: GoogleFonts.outfit(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: textColor,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            InkWell(
                              onTap: _pickCreatorKycDocument,
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: _kycMediaBase64 != null
                                      ? AppColors.primary.withValues(alpha: 0.12)
                                      : inputFill,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: _kycMediaBase64 != null
                                        ? AppColors.primary
                                        : borderColor,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      _kycMediaBase64 != null
                                          ? Icons.check_circle_rounded
                                          : Icons.upload_file_rounded,
                                      color: _kycMediaBase64 != null
                                          ? AppColors.primaryDark
                                          : subtextColor,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        _kycMediaBase64 != null
                                            ? '${tr.get('kyc_attached')}: ${_kycFileName ?? ''}'
                                            : tr.get('attach_kyc_document'),
                                        style: GoogleFonts.outfit(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: textColor,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (_kycMediaBase64 != null)
                                      TextButton(
                                        onPressed: () {
                                          setState(() {
                                            _kycMediaBase64 = null;
                                            _kycFileName = null;
                                          });
                                        },
                                        child: Text(tr.get('remove')),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            */
                          ],
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1E1E1E)
                                : const Color(0xFFFAFAFA),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: borderColor),
                          ),
                          child: CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: _creatorTermsAgreed,
                            activeColor: AppColors.primaryDark,
                            onChanged: (val) => setState(
                              () => _creatorTermsAgreed = val ?? false,
                            ),
                            title: Text(
                              tr.get('creator_terms_agree'),
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                color: textColor,
                              ),
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: 24),

                      KidButton(
                        label: _selectedRoleIndex == 0
                            ? tr.get('create_account_btn')
                            : tr.get('launch_creator_studio'),
                        isLoading: authState.isLoading,
                        onPressed: _submitRegistration,
                      ),

                      const SizedBox(height: 18),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            "${tr.get('already_have_account')} ",
                            style: GoogleFonts.outfit(
                              color: subtextColor,
                              fontSize: 13,
                            ),
                          ),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => context.canPop()
                                ? context.pop()
                                : context.go('/login'),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 8,
                              ),
                              child: Text(
                                tr.get('sign_in'),
                                style: GoogleFonts.outfit(
                                  color: AppColors.primaryDark,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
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

  Widget _buildSectionContainer({
    required bool isDark,
    required Color borderColor,
    required IconData icon,
    required String title,
    required Color textColor,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C2731) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 18, color: AppColors.primaryDark),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.outfit(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  Widget _buildTextField({
    Key? fieldKey,
    required TextEditingController controller,
    required String labelText,
    required String hintText,
    required IconData icon,
    required bool isDark,
    required Color inputFill,
    required Color textColor,
    bool obscureText = false,
    TextInputType? keyboardType,
    int? maxLength,
    int maxLines = 1,
    Widget? suffixIcon,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      key: fieldKey,
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      maxLength: maxLength,
      maxLines: maxLines,
      inputFormatters: inputFormatters,
      style: GoogleFonts.outfit(color: textColor, fontSize: 13.5),
      decoration: _inputDecoration(
        labelText: labelText,
        hintText: hintText,
        icon: icon,
        isDark: isDark,
        inputFill: inputFill,
        suffixIcon: suffixIcon,
      ),
      validator: validator,
    );
  }

  InputDecoration _inputDecoration({
    required String labelText,
    String? hintText,
    required IconData icon,
    required bool isDark,
    required Color inputFill,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      counterText: '',
      labelStyle: GoogleFonts.outfit(
        color: isDark ? Colors.white60 : AppColors.textSecondary,
        fontSize: 12.5,
      ),
      hintStyle: GoogleFonts.outfit(
        color: isDark ? Colors.white24 : Colors.grey.shade400,
        fontSize: 12,
      ),
      prefixIcon: Icon(icon, size: 20, color: AppColors.primaryDark),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: inputFill,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(
          color: isDark ? Colors.white12 : AppColors.border,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(
          color: isDark ? Colors.white12 : AppColors.border,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: Colors.redAccent, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }

  Widget _buildAgeChip(
    String band,
    String label,
    Color chipColor,
    bool isDark,
  ) {
    final isSelected = _selectedAgeBand == band;
    return GestureDetector(
      onTap: () => setState(() => _selectedAgeBand = band),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? chipColor.withValues(alpha: 0.22)
              : (isDark ? const Color(0xFF262626) : Colors.white),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? chipColor
                : (isDark ? Colors.white12 : Colors.grey.shade300),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: chipColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                color: isSelected
                    ? (isDark ? Colors.white : Colors.black87)
                    : (isDark ? Colors.white70 : Colors.grey.shade700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /* National ID KYC picker commented out
  Future<void> _pickCreatorKycDocument() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
      maxWidth: 1600,
    );
    if (picked == null) return;
    final bytes = await File(picked.path).readAsBytes();
    final b64 = base64Encode(bytes);
    if (!mounted) return;
    setState(() {
      _kycMediaBase64 = 'data:image/jpeg;base64,$b64';
      _kycFileName = picked.name;
    });
  }
  */
}
