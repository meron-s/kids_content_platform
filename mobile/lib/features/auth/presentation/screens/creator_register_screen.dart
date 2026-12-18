import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/kid_button.dart';
import '../../../../core/widgets/language_toggle_button.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../creator/presentation/widgets/creator_payout_fields.dart';
import '../providers/auth_provider.dart';

class CreatorRegisterScreen extends ConsumerStatefulWidget {
  const CreatorRegisterScreen({super.key});

  @override
  ConsumerState<CreatorRegisterScreen> createState() =>
      _CreatorRegisterScreenState();
}

class _CreatorRegisterScreenState extends ConsumerState<CreatorRegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  // Form Controllers
  final _displayNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _bioController = TextEditingController();

  // Payout Controllers
  String _selectedPaymentPref = 'TELEBIRR';
  final _paymentAccountController = TextEditingController();
  final _paymentPhoneController = TextEditingController();
  final _telebirrNameController = TextEditingController();
  final _cbeNameController = TextEditingController();

  /* KYC Document Selection commented out — creators verified by default
  static const String _kycDocumentType = 'NATIONAL_ID';
  String? _kycMediaBase64;
  String? _kycFileName;
  */

  // Compliance & Toggles
  bool _termsAgreed = true;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _displayNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _bioController.dispose();
    _paymentAccountController.dispose();
    _paymentPhoneController.dispose();
    _telebirrNameController.dispose();
    _cbeNameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final tr = ref.read(appStringsProvider);
    if (!_termsAgreed) {
      AppToast.showError(context, tr.get('creator_accept_terms_error'));
      return;
    }

    final authNotifier = ref.read(authProvider.notifier);
    final router = GoRouter.of(context);

    final success = await authNotifier.registerCreator(
      displayName: _displayNameController.text.trim(),
      email: _emailController.text.trim(),
      phone: _phoneController.text.trim().isNotEmpty
          ? _phoneController.text.trim()
          : null,
      password: _passwordController.text.trim(),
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
      // National ID KYC upload commented out
    );

    if (!mounted) return;
    if (success) {
      AppToast.showSuccess(context, tr.get('creator_registered_success'));
      router.go('/creator-studio');
    } else {
      final err = ref.read(authProvider).errorMessage;
      AppToast.showError(
        context,
        err != null && err.isNotEmpty
            ? err
            : tr.get('registration_failed_check_inputs'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(appStringsProvider);
    final authState = ref.watch(authProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final cardBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor = isDark
        ? const Color(0xFFB0B0B0)
        : AppColors.textSecondary;
    final borderColor = isDark ? const Color(0xFF2E2E2E) : AppColors.border;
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
              // Top Studio Hero Banner (Blue / Purple Theme)
              Container(
                height: 248,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? [const Color(0xFF302449), const Color(0xFF202238)]
                        : [const Color(0xFFF0E9FF), const Color(0xFFF7FAFC)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      right: -30,
                      bottom: -44,
                      child: Container(
                        width: 170,
                        height: 170,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.preTeen.withValues(
                            alpha: isDark ? 0.16 : 0.12,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: -48,
                      top: -56,
                      child: Container(
                        width: 142,
                        height: 142,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primary.withValues(
                            alpha: isDark ? 0.13 : 0.10,
                          ),
                        ),
                      ),
                    ),
                    // Back button to Login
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
                    // Language Switcher
                    const Positioned(
                      top: 12,
                      right: 16,
                      child: LanguageToggleButton(),
                    ),
                    // Central Branded Icon
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 112,
                                height: 112,
                                decoration: BoxDecoration(
                                  color: Colors.blueAccent.withValues(
                                    alpha: isDark ? 0.22 : 0.16,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              Container(
                                width: 84,
                                height: 84,
                                decoration: BoxDecoration(
                                  color: Colors.blueAccent.withValues(
                                    alpha: isDark ? 0.35 : 0.28,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.movie_filter_rounded,
                                  size: 46,
                                  color: AppColors.preTeen,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1E2845)
                                  : const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.blueAccent.withValues(
                                  alpha: isDark ? 0.4 : 0.3,
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.verified_rounded,
                                  size: 14,
                                  color: Colors.blueAccent,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  tr.get('creator_studio_portal'),
                                  style: GoogleFonts.outfit(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? Colors.blue.shade200
                                        : Colors.blue.shade800,
                                  ),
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

              // Main Form Container Card
              Container(
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(36),
                  ),
                  border: Border(top: BorderSide(color: borderColor)),
                  boxShadow: [
                    BoxShadow(
                      color: isDark
                          ? Colors.black.withValues(alpha: 0.35)
                          : const Color(0x08000000),
                      blurRadius: 16,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 30),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Role Pill Switcher (Allows switching to Family Registration)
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
                                onTap: () => context.go('/register'),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.transparent,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.shield_rounded,
                                        size: 16,
                                        color: subtextColor,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        tr.get('family_parent_role'),
                                        style: GoogleFonts.outfit(
                                          color: subtextColor,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.video_library_rounded,
                                      size: 16,
                                      color: AppColors.textPrimary,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      tr.get('creator_studio_role'),
                                      style: GoogleFonts.outfit(
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Title & Subtitle
                      Text(
                        tr.get('creator_registration'),
                        textAlign: TextAlign.center,
                        style: GoogleFonts.outfit(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: textColor,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        tr.get('creator_reg_subtitle'),
                        textAlign: TextAlign.center,
                        style: GoogleFonts.outfit(
                          fontSize: 13,
                          color: subtextColor,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Error Banner
                      if (authState.errorMessage != null &&
                          authState.errorMessage!.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppColors.accent.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                color: AppColors.accent,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  authState.errorMessage!,
                                  style: GoogleFonts.outfit(
                                    color: AppColors.accent,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],

                      // Section 1: Studio Identity
                      _buildSectionHeader(
                        icon: Icons.storefront_rounded,
                        title: tr.get('studio_channel_details'),
                        color: Colors.blueAccent,
                        textColor: textColor,
                      ),
                      const SizedBox(height: 14),

                      _buildTextField(
                        controller: _displayNameController,
                        label: tr.get('studio_or_channel_name'),
                        hint: tr.get('studio_name_example_hint'),
                        icon: Icons.movie_filter_rounded,
                        textColor: textColor,
                        subtextColor: subtextColor,
                        borderColor: borderColor,
                        inputFill: inputFill,
                        validator: (val) {
                          if (val == null || val.trim().length < 2) {
                            return tr.get('studio_name_min_length');
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      _buildTextField(
                        controller: _bioController,
                        label: tr.get('creator_bio_desc'),
                        hint: tr.get('creator_bio_example_hint'),
                        icon: Icons.description_rounded,
                        maxLines: 3,
                        textColor: textColor,
                        subtextColor: subtextColor,
                        borderColor: borderColor,
                        inputFill: inputFill,
                      ),
                      const SizedBox(height: 24),

                      // Section 2: Contact & Security
                      _buildSectionHeader(
                        icon: Icons.badge_rounded,
                        title: tr.get('business_contact_security'),
                        color: AppColors.primaryDark,
                        textColor: textColor,
                      ),
                      const SizedBox(height: 14),

                      _buildTextField(
                        controller: _emailController,
                        label: tr.get('business_email_address'),
                        hint: 'studio@ethio-kids.com',
                        icon: Icons.email_rounded,
                        keyboardType: TextInputType.emailAddress,
                        textColor: textColor,
                        subtextColor: subtextColor,
                        borderColor: borderColor,
                        inputFill: inputFill,
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return tr.get('business_email_required');
                          }
                          if (!RegExp(
                            r'^[^@]+@[^@]+\.[^@]+',
                          ).hasMatch(val.trim())) {
                            return tr.get('invalid_email_format');
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      _buildTextField(
                        controller: _phoneController,
                        label: tr.get('mobile_phone_optional'),
                        hint: tr.get('phone_hint_et'),
                        icon: Icons.phone_rounded,
                        keyboardType: TextInputType.phone,
                        textColor: textColor,
                        subtextColor: subtextColor,
                        borderColor: borderColor,
                        inputFill: inputFill,
                      ),
                      const SizedBox(height: 14),

                      _buildTextField(
                        controller: _passwordController,
                        label: tr.get('four_digit_password'),
                        hint: tr.get('enter_four_digit_password'),
                        icon: Icons.lock_rounded,
                        keyboardType: TextInputType.number,
                        maxLength: 4,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        obscureText: _obscurePassword,
                        textColor: textColor,
                        subtextColor: subtextColor,
                        borderColor: borderColor,
                        inputFill: inputFill,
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
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return tr.get('enter_password_error');
                          }
                          if (!RegExp(r'^\d{4}$').hasMatch(val.trim())) {
                            return tr.get('password_must_be_4_digits');
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 24),

                      // Section 3: Payout & Financial Settlement
                      _buildSectionHeader(
                        icon: Icons.account_balance_wallet_rounded,
                        title: tr.get('payout_settlement_section'),
                        color: Colors.amber.shade700,
                        textColor: textColor,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        tr.get('payout_request_desc'),
                        style: GoogleFonts.outfit(
                          fontSize: 12.5,
                          color: subtextColor,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 14),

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
                        cardBg: cardBg,
                        inputFill: inputFill,
                        borderColor: borderColor,
                        textColor: textColor,
                        subtextColor: subtextColor,
                      ),
                      const SizedBox(height: 20),

                      /* Section 4: KYC Identity Document Upload commented out (creators verified by default)
                      Text(
                        tr.get('upload_kyc_at_signup'),
                        style: GoogleFonts.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr.get('upload_kyc_signup_hint'),
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: subtextColor,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: inputFill,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.badge_outlined,
                              size: 20,
                              color: AppColors.primaryDark,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              tr.get('national_id'),
                              style: GoogleFonts.outfit(
                                color: textColor,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      InkWell(
                        onTap: _pickKycDocument,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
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
                      const SizedBox(height: 24),
                      */

                      // Section 4: Child Safety & Copyright Compliance
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF162036)
                              : const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.blueAccent.withValues(
                              alpha: isDark ? 0.35 : 0.25,
                            ),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Checkbox(
                              value: _termsAgreed,
                              activeColor: AppColors.primary,
                              checkColor: const Color(0xFF191D17),
                              onChanged: (val) =>
                                  setState(() => _termsAgreed = val ?? false),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  tr.get('creator_terms_agree'),
                                  style: GoogleFonts.outfit(
                                    fontSize: 12.5,
                                    color: textColor,
                                    height: 1.4,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Submit CTA
                      KidButton(
                        label: tr.get('complete_creator_registration'),
                        isLoading: authState.isLoading,
                        onPressed: _submit,
                      ),
                      const SizedBox(height: 18),

                      // Sign In navigation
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
                            onTap: () => context.go('/login'),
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
                      const SizedBox(height: 10),

                      // Switch to Parent registration
                      Center(
                        child: TextButton.icon(
                          onPressed: () => context.go('/register'),
                          icon: const Icon(
                            Icons.family_restroom_rounded,
                            size: 16,
                            color: AppColors.primaryDark,
                          ),
                          label: Text(
                            tr.get('switch_to_family_reg'),
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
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

  Widget _buildSectionHeader({
    required IconData icon,
    required String title,
    required Color color,
    required Color textColor,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.outfit(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: textColor,
              letterSpacing: -0.2,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required Color textColor,
    required Color subtextColor,
    required Color borderColor,
    required Color inputFill,
    TextInputType keyboardType = TextInputType.text,
    bool obscureText = false,
    Widget? suffixIcon,
    int? maxLength,
    List<TextInputFormatter>? inputFormatters,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
            color: textColor,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          obscureText: obscureText,
          maxLength: maxLength,
          inputFormatters: inputFormatters,
          maxLines: maxLines,
          style: GoogleFonts.outfit(color: textColor, fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            counterText: '',
            hintStyle: GoogleFonts.outfit(
              color: subtextColor.withValues(alpha: 0.6),
              fontSize: 13,
            ),
            prefixIcon: Icon(icon, size: 20, color: subtextColor),
            suffixIcon: suffixIcon,
            filled: true,
            fillColor: inputFill,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: borderColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: const BorderSide(color: AppColors.primary, width: 2),
            ),
          ),
          validator: validator,
        ),
      ],
    );
  }

  /* National ID KYC picker commented out
  Future<void> _pickKycDocument() async {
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
