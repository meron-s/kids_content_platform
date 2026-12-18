import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_provider.dart';
// import '../../../../core/widgets/app_toast.dart';
// import '../../../../core/network/api_exceptions.dart';
// import '../../data/models/subscription_model.dart';
import '../providers/subscription_provider.dart';
import '../widgets/receipt_payment_section.dart';
// import 'chapa_checkout_webview.dart'; // Legacy Chapa/Stripe checkout webview commented out

class SubscriptionModal extends ConsumerStatefulWidget {
  const SubscriptionModal({super.key});

  static Future<bool?> show(BuildContext context) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const SubscriptionModal(),
    );
  }

  @override
  ConsumerState<SubscriptionModal> createState() => _SubscriptionModalState();
}

class _SubscriptionModalState extends ConsumerState<SubscriptionModal> {
  /* Legacy Chapa & Stripe selection state commented out
  bool _isProcessing = false;
  String _selectedProvider = 'CHAPA'; 
  String _selectedInterval = 'MONTHLY';
  String? _selectedPlanId;
  */

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(subscriptionProvider.notifier).loadSubscriptionData();
    });
  }

  /* Legacy Chapa & Stripe direct checkout handler commented out
  Future<void> _handleDirectCheckout(SubscriptionPlanModel plan) async {
    setState(() => _isProcessing = true);
    final tr = ref.read(appStringsProvider);

    try {
      final isStripe = _selectedProvider == 'STRIPE';
      final checkoutData = await ref
          .read(subscriptionProvider.notifier)
          .createCheckout(
            planId: plan.id,
            provider: _selectedProvider,
            priceEtb: isStripe ? null : plan.priceEtb,
            priceUsd: isStripe ? (plan.priceUsd ) : null,
          );

      if (!mounted) return;
      setState(() => _isProcessing = false);

      if (checkoutData == null) {
        final err = ref.read(subscriptionProvider).errorMessage;
        AppToast.showError(
          context,
          (err != null && err.isNotEmpty) ? err : tr.get('error'),
        );
        return;
      }

      final reference = checkoutData['reference'] as String? ?? '';
      final checkoutUrl = checkoutData['checkoutUrl'] as String? ?? '';

      if (checkoutUrl.isNotEmpty && checkoutUrl.startsWith('http')) {
        final completed = await ChapaCheckoutWebView.open(
          context,
          checkoutUrl: checkoutUrl,
          reference: reference,
          provider: _selectedProvider,
          onVerify: (refCode) async {
            return await ref
                .read(subscriptionProvider.notifier)
                .confirmPaymentAndRefresh(provider: _selectedProvider, reference: refCode);
          },
        );

        if (completed == true && mounted && ref.read(subscriptionProvider).hasActiveSubscription) {
          Navigator.of(context).pop(true);
        } else {
          final isConfirmed = await ref
              .read(subscriptionProvider.notifier)
              .confirmPaymentAndRefresh(provider: _selectedProvider, reference: reference);

          if (isConfirmed && mounted) {
            Navigator.of(context).pop(true);
          }
        }
      } else {
        if (mounted) {
          AppToast.showError(
            context,
            tr.get('invalid_checkout_url'),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        AppToast.showError(context, ApiException.extractMessage(e));
      }
    }
  }
  */

  @override
  Widget build(BuildContext context) {
    final tr = ref.watch(appStringsProvider);
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final subState = ref.watch(subscriptionProvider);

    final bg = isDark ? const Color(0xFF121212) : AppColors.background;
    final heroBg = isDark ? AppColors.primaryDarkContainer : AppColors.surfaceSubtle;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor = isDark ? const Color(0xFFB0B0B0) : AppColors.textSecondary;

    final currentSub = subState.subscription;
    final hasActive = currentSub?.hasActiveSubscription ?? false;

    // 1. IF USER ALREADY HAS ACTIVE SUBSCRIPTION, SHOW ACTIVE STATUS POPUP!
    if (hasActive) {
      final days = currentSub?.daysRemaining ?? 30;
      final planTitle = tr.translatePlanName(currentSub?.planName);

      return Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.65,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          boxShadow: const [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 24,
              offset: Offset(0, -6),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4.5,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black12,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.primary, width: 2),
                  ),
                  child: const Icon(
                    Icons.verified_rounded,
                    color: AppColors.primaryDark,
                    size: 40,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  tr.get('you_are_subscribed'),
                  style: GoogleFonts.outfit(
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$planTitle • ${tr.get('active_subscription')}',
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
                ),
                const SizedBox(height: 14),

                // Days Remaining Pill
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    color: heroBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.timer_outlined, color: AppColors.primaryDark, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        tr.get('days_remaining_count', {'days': '$days'}),
                        style: GoogleFonts.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Unlocked Benefits
                _buildFeatureItem(
                  tr.get('unlimited_cartoons_edu'),
                  textColor,
                ),
                const SizedBox(height: 8),
                _buildFeatureItem(
                  tr.get('ad_free_safe_env'),
                  textColor,
                ),
                const SizedBox(height: 20),

                // OK / Start Watching Button
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.textPrimary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(
                      tr.get('ok_start_watching'),
                      style: GoogleFonts.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      );
    }

    // 2. UNPAID: TELEBIRR / CBE TRANSFER & LINKS.ET RECEIPT VERIFICATION
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 24,
            offset: Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top drag indicator
              Center(
                child: Container(
                  width: 44,
                  height: 4.5,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),

              // Title Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.star_rounded,
                      color: AppColors.primaryDark,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tr.get('ethio_kids_family_pass'),
                      style: GoogleFonts.outfit(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: textColor,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: subtextColor, size: 22),
                    onPressed: () => Navigator.of(context).pop(false),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              Flexible(
                child: SingleChildScrollView(
                  child: ReceiptPaymentSection(
                    compact: true,
                    onVerifiedSuccess: () {
                      if (mounted) {
                        Navigator.of(context).pop(true);
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureItem(String text, Color textColor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: const BoxDecoration(
            color: AppColors.primary,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.check, size: 13, color: AppColors.textPrimary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.outfit(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
        ),
      ],
    );
  }
}
