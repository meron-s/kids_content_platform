import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../data/models/subscription_model.dart';
import '../providers/subscription_provider.dart';

class ReceiptPaymentSection extends ConsumerStatefulWidget {
  final VoidCallback onVerifiedSuccess;
  final bool compact;

  const ReceiptPaymentSection({
    super.key,
    required this.onVerifiedSuccess,
    this.compact = false,
  });

  @override
  ConsumerState<ReceiptPaymentSection> createState() =>
      _ReceiptPaymentSectionState();
}

class _ReceiptPaymentSectionState extends ConsumerState<ReceiptPaymentSection> {
  static const int _maxLinksEtBase64Bytes = 5 * 1024 * 1024;
  String _selectedRegion = 'ETHIOPIA'; // 'ETHIOPIA' or 'INTERNATIONAL'
  String _selectedProvider = 'TELEBIRR'; // 'TELEBIRR' or 'CBE_BIRR'
  String? _selectedIntlMethodId;
  String _selectedInterval = 'MONTHLY';
  String? _selectedPlanId;
  Uint8List? _receiptBytes;
  String? _receiptBase64;
  String? _receiptFileName;

  Future<void> _pickReceiptImage(AppStrings tr) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1600,
        maxHeight: 2400,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final encoded = base64Encode(bytes);
      if (encoded.length > _maxLinksEtBase64Bytes) {
        if (!mounted) return;
        AppToast.showError(
          context,
          'Receipt image is too large. Please choose a smaller screenshot.',
        );
        return;
      }
      if (!mounted) return;
      setState(() {
        _receiptBytes = bytes;
        _receiptBase64 = encoded;
        _receiptFileName = picked.name;
      });
    } catch (_) {
      if (!mounted) return;
      AppToast.showError(context, tr.get('something_went_wrong'));
    }
  }

  Future<void> _copyAccountNumber(String accountNumber, AppStrings tr) async {
    if (accountNumber.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: accountNumber));
    if (!mounted) return;
    AppToast.showSuccess(
      context,
      tr.get('account_copied', {'account': accountNumber}),
    );
  }

  Future<void> _submitVerification({
    required SubscriptionPlanModel plan,
    required bool accountConfigured,
    required String effectiveProvider,
    String? methodId,
    String? methodName,
    required AppStrings tr,
  }) async {
    if (!accountConfigured) {
      AppToast.showError(
        context,
        effectiveProvider == 'INTERNATIONAL'
            ? tr.get('international_account_not_configured')
            : tr.get('payment_account_not_configured'),
      );
      return;
    }
    if (_receiptBase64 == null || _receiptBase64!.isEmpty) {
      AppToast.showError(context, tr.get('receipt_required_error'));
      return;
    }

    final result = await ref
        .read(subscriptionProvider.notifier)
        .verifyReceiptAndActivate(
          planId: plan.id,
          provider: effectiveProvider,
          imageBase64: _receiptBase64!,
          planName: plan.name,
          methodId: methodId,
          methodName: methodName,
        );

    if (!mounted) return;
    if (result.activated) {
      widget.onVerifiedSuccess();
    } else if (result.pendingReview) {
      _showPendingReviewDialog(tr);
    } else {
      final err = ref.read(subscriptionProvider).errorMessage;
      AppToast.showError(
        context,
        (err != null && err.isNotEmpty) ? err : tr.get('error'),
      );
    }
  }

  void _showPendingReviewDialog(AppStrings tr) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.hourglass_top_rounded,
                color: AppColors.primaryDark,
                size: 32,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              tr.get('receipt_submitted_title'),
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Text(
              tr.get('receipt_submitted_pending_desc'),
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(fontSize: 13, color: Colors.grey, height: 1.4),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _clearReceiptImage();
            },
            child: Text(
              tr.get('ok'),
              style: GoogleFonts.outfit(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(appStringsProvider);
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final subState = ref.watch(subscriptionProvider);

    final cardBg = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final heroBg = isDark ? AppColors.primaryDarkContainer : AppColors.surfaceSubtle;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor = isDark ? const Color(0xFFB0B0B0) : AppColors.textSecondary;
    final borderColor = isDark ? const Color(0xFF2E2E2E) : AppColors.border;

    final defaultMonthlyPlan = SubscriptionPlanModel(
      id: 'plan-monthly',
      name: tr.get('premium_monthly_name'),
      slug: 'monthly',
      interval: 'MONTHLY',
      priceEtb: 199.0,
      priceUsd: 1.99,
    );
    final defaultQuarterlyPlan = SubscriptionPlanModel(
      id: 'plan-quarterly',
      name: tr.get('premium_quarterly_name'),
      slug: 'quarterly',
      interval: 'QUARTERLY',
      priceEtb: 499.0,
      priceUsd: 4.99,
    );
    final defaultAnnualPlan = SubscriptionPlanModel(
      id: 'plan-annual',
      name: tr.get('premium_annual_name'),
      slug: 'annual',
      interval: 'ANNUAL',
      priceEtb: 1499.0,
      priceUsd: 19.99,
    );

    final List<SubscriptionPlanModel> selectablePlans = [];
    for (final interval in ['MONTHLY', 'QUARTERLY', 'ANNUAL']) {
      final serverPlan = subState.plans.cast<SubscriptionPlanModel?>().firstWhere(
            (p) => p != null && p.interval.toUpperCase() == interval && p.priceEtb > 0,
            orElse: () => null,
          );
      if (interval == 'MONTHLY') {
        selectablePlans.add(serverPlan ?? defaultMonthlyPlan);
      } else if (interval == 'QUARTERLY') {
        selectablePlans.add(serverPlan ?? defaultQuarterlyPlan);
      } else {
        selectablePlans.add(serverPlan ?? defaultAnnualPlan);
      }
    }

    final selectedPlan = selectablePlans.firstWhere(
      (p) =>
          p.id == _selectedPlanId ||
          p.interval.toUpperCase() == _selectedInterval.toUpperCase(),
      orElse: () => selectablePlans.first,
    );

    final isInternational = _selectedRegion == 'INTERNATIONAL';
    String formatPlanPrice(SubscriptionPlanModel plan) {
      if (isInternational) {
        final usd = plan.priceUsd ?? (plan.priceEtb / 100).clamp(1.0, 999.0);
        final formatted =
            usd % 1 == 0 ? usd.toInt().toString() : usd.toStringAsFixed(2);
        return tr.get('price_usd_label', {'price': formatted});
      }
      return tr.get('price_etb_label', {'price': '${plan.priceEtb.toInt()}'});
    }

    final priceDisplay = formatPlanPrice(selectedPlan);
    final periodDisplay = selectedPlan.interval == 'ANNUAL'
        ? tr.get('per_year_suffix')
        : (selectedPlan.interval == 'QUARTERLY'
            ? tr.get('per_3_months_suffix')
            : tr.get('per_month_suffix'));

    final accounts = subState.paymentAccounts;

    // Build configured Ethiopian methods dynamically; if neither is set yet, show fallback notice cleanly
    final ethiopianMethods = <({
      String id,
      String label,
      String accountNumber,
      String accountName,
      String logoUrl,
      String fallbackAsset,
    })>[
      if (accounts.hasTelebirr || !accounts.hasCbe)
        (
          id: 'TELEBIRR',
          label: tr.get('telebirr'),
          accountNumber: accounts.telebirrAccount,
          accountName: accounts.telebirrAccountName,
          logoUrl: accounts.telebirrLogoUrl,
          fallbackAsset: 'assets/logos/tele_birr.png',
        ),
      if (accounts.hasCbe || !accounts.hasTelebirr)
        (
          id: 'CBE_BIRR',
          label: tr.get('cbe_bank'),
          accountNumber: accounts.cbeAccount,
          accountName: accounts.cbeAccountName,
          logoUrl: accounts.cbeLogoUrl,
          fallbackAsset: 'assets/logos/cbe.jpeg',
        ),
    ];

    final activeEthiopiaMethod = ethiopianMethods.firstWhere(
      (m) => m.id == _selectedProvider,
      orElse: () => ethiopianMethods.first,
    );

    final intlMethods = accounts.internationalAccounts;
    final selectedIntlMethod = intlMethods.isNotEmpty
        ? intlMethods.firstWhere(
            (m) => m.id == _selectedIntlMethodId,
            orElse: () => intlMethods.first,
          )
        : null;

    final effectiveProvider =
        isInternational ? 'INTERNATIONAL' : activeEthiopiaMethod.id;
    final accountNumber = isInternational
        ? (selectedIntlMethod?.accountNumber ?? '')
        : activeEthiopiaMethod.accountNumber;
    final accountName = isInternational
        ? (selectedIntlMethod?.accountName ?? '')
        : activeEthiopiaMethod.accountName;
    final activeInstructions =
        isInternational ? (selectedIntlMethod?.instructions ?? '') : '';
    final activeLogoUrl = isInternational
        ? (selectedIntlMethod?.logoUrl ?? '')
        : activeEthiopiaMethod.logoUrl;
    final activeFallbackAsset =
        isInternational ? '' : activeEthiopiaMethod.fallbackAsset;
    final accountConfigured = accountNumber.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.compact) ...[
          Text(
            tr.get('subscription_plans_title'),
            style: GoogleFonts.outfit(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: subtextColor,
            ),
          ),
          const SizedBox(height: 10),
        ],

        // 1. Plan Tier Selector
        Row(
          children: selectablePlans.map((plan) {
            final isSelected =
                plan.interval.toUpperCase() == selectedPlan.interval.toUpperCase();
            final planPrice = formatPlanPrice(plan);
            final planIntervalLabel = plan.interval == 'ANNUAL'
                ? tr.get('duration_1_year')
                : (plan.interval == 'QUARTERLY'
                    ? tr.get('duration_3_months')
                    : tr.get('duration_1_month'));
            final discountBadge = plan.interval == 'ANNUAL'
                ? tr.get('save_25')
                : (plan.interval == 'QUARTERLY' ? tr.get('save_16') : null);

            return Expanded(
              child: GestureDetector(
                onTap: () => setState(() {
                  _selectedPlanId = plan.id;
                  _selectedInterval = plan.interval;
                }),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: EdgeInsets.symmetric(
                    vertical: widget.compact ? 8 : 10,
                    horizontal: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? (isDark
                            ? AppColors.primaryDarkContainer
                            : AppColors.primaryLight)
                        : cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected ? AppColors.primary : borderColor,
                      width: isSelected ? 2.0 : 1.0,
                    ),
                  ),
                  child: Column(
                    children: [
                      if (!widget.compact && discountBadge != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          margin: const EdgeInsets.only(bottom: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            discountBadge,
                            style: GoogleFonts.outfit(
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      Text(
                        planIntervalLabel,
                        style: GoogleFonts.outfit(
                          fontSize: widget.compact ? 11 : 12,
                          fontWeight: FontWeight.w700,
                          color: isSelected ? AppColors.primaryDark : textColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        planPrice,
                        style: GoogleFonts.outfit(
                          fontSize: widget.compact ? 12 : 13,
                          fontWeight: FontWeight.w900,
                          color: isSelected ? AppColors.primaryDark : textColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        SizedBox(height: widget.compact ? 12 : 16),

        // 2. Hero Plan Value Card
        Container(
          padding: EdgeInsets.all(widget.compact ? 16 : 20),
          decoration: BoxDecoration(
            color: heroBg,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.35),
              width: 1.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      tr.translatePlanName(selectedPlan.name),
                      style: GoogleFonts.outfit(
                        color:
                            isDark ? AppColors.primary : AppColors.primaryDark,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.verified_rounded,
                    size: 20,
                    color: AppColors.primaryDark,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    priceDisplay,
                    style: GoogleFonts.outfit(
                      fontSize: widget.compact ? 28 : 32,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primaryDark,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    periodDisplay,
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: subtextColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _featureCheck(tr.get('unlimited_cartoons_edu'), textColor),
              _featureCheck(tr.get('ad_free_safe_env'), textColor),
              _featureCheck(tr.get('parental_timer_controls'), textColor),
              if (!widget.compact)
                _featureCheck(tr.get('up_to_4_profiles'), textColor),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 3. Payment Region (Ethiopia vs International) & Method Selector
        Text(
          tr.get('payment_region_label'),
          style: GoogleFonts.outfit(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: textColor,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  key: const ValueKey('payment_region_ETHIOPIA'),
                  onTap: () => setState(() => _selectedRegion = 'ETHIOPIA'),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: !isInternational
                          ? AppColors.primary
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 17,
                          color: !isInternational
                              ? AppColors.textPrimary
                              : subtextColor,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          tr.get('ethiopia'),
                          style: GoogleFonts.outfit(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: !isInternational
                                ? AppColors.textPrimary
                                : textColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  key: const ValueKey('payment_region_INTERNATIONAL'),
                  onTap: () => setState(() => _selectedRegion = 'INTERNATIONAL'),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: isInternational
                          ? AppColors.primary
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.public_rounded,
                          size: 17,
                          color: isInternational
                              ? AppColors.textPrimary
                              : subtextColor,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          tr.get('international'),
                          style: GoogleFonts.outfit(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: isInternational
                                ? AppColors.textPrimary
                                : textColor,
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
        const SizedBox(height: 14),

        Text(
          tr.get('select_payment_method'),
          style: GoogleFonts.outfit(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: textColor,
          ),
        ),
        const SizedBox(height: 8),
        if (!isInternational)
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: ethiopianMethods
                  .map(
                    (m) => _providerTab(
                      id: m.id,
                      label: m.label,
                      logoUrl: m.logoUrl,
                      logoAsset: m.fallbackAsset,
                      isSelected: activeEthiopiaMethod.id == m.id,
                      textColor: textColor,
                      onTap: () => setState(() => _selectedProvider = m.id),
                    ),
                  )
                  .toList(),
            ),
          )
        else if (intlMethods.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: intlMethods
                  .map(
                    (m) => _providerTab(
                      id: 'INTL_${m.id}',
                      label: m.name,
                      logoUrl: m.logoUrl,
                      logoAsset: '',
                      isSelected: selectedIntlMethod?.id == m.id,
                      textColor: textColor,
                      onTap: () => setState(() => _selectedIntlMethodId = m.id),
                    ),
                  )
                  .toList(),
            ),
          ),
        const SizedBox(height: 12),

        // 4. Admin Account Card + One-Tap Copy
        Container(
          key: const ValueKey('admin_payment_account_card'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: accountConfigured
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _buildMethodLogo(
                          logoUrl: activeLogoUrl,
                          fallbackAsset: activeFallbackAsset,
                          size: 36,
                          borderRadius: 10,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (accountName.isNotEmpty) ...[
                                Text(
                                  accountName,
                                  style: GoogleFonts.outfit(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: subtextColor,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                              ],
                              SelectableText(
                                accountNumber,
                                style: GoogleFonts.outfit(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: textColor,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonalIcon(
                          key: const ValueKey('copy_account_btn'),
                          onPressed: () => _copyAccountNumber(accountNumber, tr),
                          style: FilledButton.styleFrom(
                            backgroundColor:
                                AppColors.primary.withValues(alpha: 0.16),
                            foregroundColor: AppColors.primaryDark,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.copy_rounded, size: 16),
                          label: Text(
                            tr.get('copy_account'),
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (activeInstructions.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        activeInstructions,
                        style: GoogleFonts.outfit(
                          fontSize: 11.5,
                          color: subtextColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                )
              : Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: subtextColor,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isInternational
                            ? tr.get('international_account_not_configured')
                            : tr.get('payment_account_not_configured'),
                        style: GoogleFonts.outfit(
                          fontSize: 12.5,
                          color: subtextColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 12),

        // 5. Upload Payment Receipt Screenshot
        _buildReceiptUploadSection(
          tr: tr,
          isDark: isDark,
          cardBg: cardBg,
          borderColor: borderColor,
          textColor: textColor,
          subtextColor: subtextColor,
          priceDisplay: priceDisplay,
          isCheckingOut: subState.isCheckingOut,
        ),
        const SizedBox(height: 18),

        // 6. Verify Receipt & Activate Button
        SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            key: const ValueKey('verify_receipt_submit_btn'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.textPrimary,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            onPressed: subState.isCheckingOut
                ? null
                : () => _submitVerification(
                      plan: selectedPlan,
                      accountConfigured: accountConfigured,
                      effectiveProvider: effectiveProvider,
                      methodId: selectedIntlMethod?.id,
                      methodName: selectedIntlMethod?.name,
                      tr: tr,
                    ),
            child: subState.isCheckingOut
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        tr.get('verifying_payment'),
                        style: GoogleFonts.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  )
                : Text(
                    isInternational
                        ? tr.get('submit_receipt_btn', {'price': priceDisplay})
                        : tr.get('verify_and_activate_btn', {'price': priceDisplay}),
                    style: GoogleFonts.outfit(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textPrimary,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildMethodLogo({
    required String logoUrl,
    required String fallbackAsset,
    double size = 20,
    double borderRadius = 4,
  }) {
    if (logoUrl.startsWith('data:image/')) {
      final commaIdx = logoUrl.indexOf(',');
      if (commaIdx != -1) {
        try {
          final bytes = base64Decode(logoUrl.substring(commaIdx + 1));
          return ClipRRect(
            borderRadius: BorderRadius.circular(borderRadius),
            child: Image.memory(
              bytes,
              width: size,
              height: size,
              fit: BoxFit.cover,
            ),
          );
        } catch (_) {}
      }
    }

    if (logoUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.network(
          ApiEndpoints.resolveUrl(logoUrl),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallbackAsset.isNotEmpty
              ? Image.asset(fallbackAsset, width: size, height: size, fit: BoxFit.contain)
              : Icon(Icons.public_rounded, size: size * 0.85, color: AppColors.primaryDark),
        ),
      );
    }

    if (fallbackAsset.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.asset(
          fallbackAsset,
          width: size,
          height: size,
          fit: BoxFit.contain,
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Icon(
        Icons.public_rounded,
        size: size * 0.65,
        color: AppColors.primaryDark,
      ),
    );
  }

  Widget _providerTab({
    required String id,
    required String label,
    required String logoUrl,
    required String logoAsset,
    required bool isSelected,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        key: ValueKey('payment_provider_$id'),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildMethodLogo(
                logoUrl: logoUrl,
                fallbackAsset: logoAsset,
                size: 20,
                borderRadius: 4,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: isSelected ? AppColors.textPrimary : textColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _featureCheck(String title, Color textColor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: const BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check,
              size: 13,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _clearReceiptImage() {
    setState(() {
      _receiptBytes = null;
      _receiptBase64 = null;
      _receiptFileName = null;
    });
  }

  void _showReceiptPreviewDialog() {
    final bytes = _receiptBytes;
    if (bytes == null) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: Material(
                color: Colors.black.withValues(alpha: 0.65),
                shape: const CircleBorder(),
                child: IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReceiptUploadSection({
    required AppStrings tr,
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color textColor,
    required Color subtextColor,
    required String priceDisplay,
    required bool isCheckingOut,
  }) {
    final bytes = _receiptBytes;
    if (bytes != null && _receiptBase64 != null) {
      final previewHeight = widget.compact ? 128.0 : 164.0;
      return Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.primary, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: previewHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  GestureDetector(
                    onTap: _showReceiptPreviewDialog,
                    child: Image.memory(
                      bytes,
                      fit: BoxFit.cover,
                    ),
                  ),
                  IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.16),
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.24),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Tooltip(
                      message: tr.get('remove'),
                      child: Material(
                        color: Colors.black.withValues(alpha: 0.58),
                        shape: const CircleBorder(),
                        child: InkWell(
                          key: const ValueKey('remove_receipt_btn'),
                          customBorder: const CircleBorder(),
                          onTap: isCheckingOut ? null : _clearReceiptImage,
                          child: const Padding(
                            padding: EdgeInsets.all(7),
                            child: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: 14,
                vertical: widget.compact ? 9 : 11,
              ),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: isDark ? 0.12 : 0.08),
                border: Border(
                  top: BorderSide(
                    color: AppColors.primary.withValues(alpha: 0.35),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: const Color(0xFF16A34A).withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF16A34A),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          tr.get('receipt_photo_attached'),
                          style: GoogleFonts.outfit(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                        if (_receiptFileName != null &&
                            _receiptFileName!.isNotEmpty)
                          Text(
                            _receiptFileName!,
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              color: subtextColor,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      key: const ValueKey('upload_receipt_btn'),
                      onTap: isCheckingOut ? null : () => _pickReceiptImage(tr),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: borderColor),
                        ),
                        child: Text(
                          tr.get('change_photo'),
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final dashColor = isDark
        ? Colors.white.withValues(alpha: 0.24)
        : AppColors.primaryDark.withValues(alpha: 0.38);

    return Material(
      color: isDark
          ? Colors.white.withValues(alpha: 0.035)
          : AppColors.primary.withValues(alpha: 0.045),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        key: const ValueKey('upload_receipt_btn'),
        onTap: isCheckingOut ? null : () => _pickReceiptImage(tr),
        borderRadius: BorderRadius.circular(20),
        child: CustomPaint(
          painter: _DashedBorderPainter(
            color: dashColor,
            strokeWidth: 1.5,
            radius: 20,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 20,
              vertical: widget.compact ? 16 : 22,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: widget.compact ? 44 : 52,
                  height: widget.compact ? 44 : 52,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(
                      alpha: isDark ? 0.18 : 0.24,
                    ),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Icon(
                    Icons.add_photo_alternate_rounded,
                    color: isDark ? AppColors.primary : AppColors.primaryDark,
                    size: widget.compact ? 22 : 26,
                  ),
                ),
                SizedBox(height: widget.compact ? 10 : 12),
                Text(
                  tr.get('upload_receipt_photo'),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tr.get('send_amount_to_account', {'price': priceDisplay}),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: subtextColor,
                  ),
                ),
                SizedBox(height: widget.compact ? 10 : 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(100),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.photo_library_outlined,
                        size: 15,
                        color: isDark ? AppColors.primary : AppColors.primaryDark,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        tr.get('choose_from_gallery'),
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  static const double _dashWidth = 6;
  static const double _dashGap = 4;

  final Color color;
  final double strokeWidth;
  final double radius;

  const _DashedBorderPainter({
    required this.color,
    required this.strokeWidth,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final inset = strokeWidth / 2;
    final rect = Rect.fromLTWH(
      inset,
      inset,
      (size.width - strokeWidth).clamp(0.0, double.infinity),
      (size.height - strokeWidth).clamp(0.0, double.infinity),
    );
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final path = Path()..addRRect(rrect);

    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + _dashWidth).clamp(0.0, metric.length).toDouble();
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += _dashWidth + _dashGap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.radius != radius;
  }
}
