import 'package:flutter/material.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/theme/app_colors.dart';

/// Shared creator payout settings section showing Telebirr (logo + number + holder name)
/// followed by CBE (logo + account number + holder name).
class CreatorPayoutFields extends StatelessWidget {
  final AppStrings tr;
  final String selectedMethod;
  final ValueChanged<String> onMethodChanged;
  final TextEditingController telebirrController;
  final TextEditingController telebirrHolderController;
  final TextEditingController cbeController;
  final TextEditingController cbeHolderController;
  final bool isDark;
  final Color cardBg;
  final Color inputFill;
  final Color borderColor;
  final Color textColor;
  final Color subtextColor;

  const CreatorPayoutFields({
    super.key,
    required this.tr,
    required this.selectedMethod,
    required this.onMethodChanged,
    required this.telebirrController,
    required this.telebirrHolderController,
    required this.cbeController,
    required this.cbeHolderController,
    required this.isDark,
    required this.cardBg,
    required this.inputFill,
    required this.borderColor,
    required this.textColor,
    required this.subtextColor,
  });

  @override
  Widget build(BuildContext context) {
    final normalizedPref = selectedMethod.toUpperCase();
    final isTelebirrPrimary =
        normalizedPref != 'CBE' && normalizedPref != 'CBE_BIRR';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildAccountCard(
          methodId: 'TELEBIRR',
          logoAsset: 'assets/logos/tele_birr.png',
          title: _label('telebirr', tr.isAmharic ? 'ቴሌብር' : 'Telebirr'),
          isPrimary: isTelebirrPrimary,
          accentColor: const Color(0xFF0072CE),
          accountController: telebirrController,
          accountLabel: _label(
            'telebirr_account_label',
            tr.isAmharic ? 'የቴሌብር ስልክ ቁጥር' : 'Telebirr Number',
          ),
          accountHint: '0911223344',
          keyboardType: TextInputType.phone,
          holderController: telebirrHolderController,
          holderLabel: _label(
            'telebirr_holder_name_label',
            tr.isAmharic ? 'የቴሌብር ሂሳብ ባለቤት ስም' : 'Telebirr Account Holder Name',
          ),
          holderHint: _label(
            'payout_holder_hint',
            tr.isAmharic
                ? 'ከባንክ ሂሳብዎ ስም ጋር መመሳሰል አለበት'
                : 'Must match your bank account',
          ),
        ),
        const SizedBox(height: 12),
        _buildAccountCard(
          methodId: 'CBE_BIRR',
          logoAsset: 'assets/logos/cbe.jpeg',
          title: _label('cbe', tr.isAmharic ? 'ሲቢኢ ብር' : 'CBE Birr'),
          isPrimary: !isTelebirrPrimary,
          accentColor: const Color(0xFF7A1D5A),
          accountController: cbeController,
          accountLabel: _label(
            'cbe_account_number_label',
            tr.isAmharic ? 'የሲቢኢ ሂሳብ ቁጥር' : 'CBE Account Number',
          ),
          accountHint: '1000123456789',
          keyboardType: TextInputType.number,
          holderController: cbeHolderController,
          holderLabel: _label(
            'cbe_holder_name_label',
            tr.isAmharic ? 'የሲቢኢ ሂሳብ ባለቤት ስም' : 'CBE Account Holder Name',
          ),
          holderHint: _label(
            'payout_holder_hint',
            tr.isAmharic
                ? 'ከባንክ ሂሳብዎ ስም ጋር መመሳሰል አለበት'
                : 'Must match your bank account',
          ),
        ),
      ],
    );
  }

  Widget _buildAccountCard({
    required String methodId,
    required String logoAsset,
    required String title,
    required bool isPrimary,
    required Color accentColor,
    required TextEditingController accountController,
    required String accountLabel,
    required String accountHint,
    required TextInputType keyboardType,
    required TextEditingController holderController,
    required String holderLabel,
    required String holderHint,
  }) {
    final activeBorder = isPrimary ? AppColors.primary : borderColor;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isPrimary
            ? AppColors.primary.withValues(alpha: isDark ? 0.08 : 0.05)
            : cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: activeBorder, width: isPrimary ? 1.5 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => onMethodChanged(methodId),
            borderRadius: BorderRadius.circular(10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset(
                    logoAsset,
                    width: 28,
                    height: 28,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isPrimary
                        ? accentColor.withValues(alpha: 0.14)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isPrimary ? accentColor : borderColor,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isPrimary
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 14,
                        color: isPrimary ? accentColor : subtextColor,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        _label(
                          'primary_label',
                          tr.isAmharic ? 'ዋና' : 'Primary',
                        ),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isPrimary ? accentColor : subtextColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: accountController,
            cursorColor: AppColors.primary,
            keyboardType: keyboardType,
            style: TextStyle(color: textColor, fontSize: 14),
            decoration: _fieldDecoration(
              labelText: accountLabel,
              hintText: accountHint,
              prefix: Padding(
                padding: const EdgeInsets.all(10),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.asset(
                    logoAsset,
                    width: 20,
                    height: 20,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: holderController,
            cursorColor: AppColors.primary,
            style: TextStyle(color: textColor, fontSize: 13.5),
            decoration: _fieldDecoration(
              labelText: holderLabel,
              hintText: holderHint,
              prefix: Icon(Icons.badge_outlined, color: subtextColor, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required String labelText,
    String? hintText,
    Widget? prefix,
  }) {
    return InputDecoration(
      filled: true,
      fillColor: inputFill,
      labelText: labelText,
      hintText: hintText,
      hintStyle: TextStyle(
        color: subtextColor.withValues(alpha: 0.65),
        fontSize: 13,
      ),
      labelStyle: TextStyle(color: subtextColor, fontSize: 13),
      prefixIcon: prefix,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    );
  }

  /// Resolves a translation key with a safe fallback.
  /// Prevents raw keys like "telebirr_account_label" from showing up if a
  /// translation bundle is missing/out of date at runtime.
  String _label(String key, String fallback) {
    final value = tr.get(key).trim();
    if (value.isEmpty || value == key) return fallback;
    return value;
  }
}
