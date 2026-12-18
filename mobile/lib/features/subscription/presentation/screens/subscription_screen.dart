import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_provider.dart';
// import '../../../../core/widgets/app_toast.dart';
// import '../../../../core/network/api_exceptions.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../parent/presentation/providers/parent_provider.dart';
import '../providers/subscription_provider.dart';
import '../widgets/receipt_payment_section.dart';
// import 'chapa_checkout_webview.dart'; // Legacy Chapa/Stripe checkout webview commented out

class SubscriptionScreen extends ConsumerStatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  ConsumerState<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends ConsumerState<SubscriptionScreen> {
  /* Legacy Chapa & Stripe selection state commented out
  bool _isProcessing = false;
  String _selectedProvider = 'CHAPA'; // 'CHAPA' or 'STRIPE'
  bool _providerManuallySelected = false;
  String _selectedInterval = 'MONTHLY'; // 'MONTHLY', 'QUARTERLY', 'ANNUAL'
  String? _selectedPlanId;
  */

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(subscriptionProvider.notifier).loadSubscriptionData();
    });
  }

  Future<void> _confirmSwitchAccount(BuildContext context, AppStrings tr) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(tr.get('switch_account')),
        content: Text(tr.get('switch_account_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(tr.get('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              tr.get('log_out'),
              style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      await ref.read(authProvider.notifier).logout();
      if (mounted && context.mounted) {
        context.go('/login');
      }
    }
  }

  /* Legacy Chapa & Stripe checkout handler commented out in favor of ReceiptPaymentSection
  Future<void> _handlePayment({
    required SubscriptionPlanModel plan,
    required AppStrings tr,
  }) async {
    setState(() => _isProcessing = true);
    final isStripe = _selectedProvider == 'STRIPE';

    try {
      final checkoutData = await ref
          .read(subscriptionProvider.notifier)
          .createCheckout(
            planId: plan.id,
            provider: _selectedProvider,
            priceEtb: isStripe ? null : plan.priceEtb,
            priceUsd: isStripe ? (plan.priceUsd ?? 1.99) : null,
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
          _showCelebrationDialog(context, tr);
        } else {
          final isConfirmed = await ref
              .read(subscriptionProvider.notifier)
              .confirmPaymentAndRefresh(provider: _selectedProvider, reference: reference);

          if (isConfirmed && mounted) {
            _showCelebrationDialog(context, tr);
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

  void _showCelebrationDialog(BuildContext context, AppStrings tr) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: AppColors.primaryLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.verified_rounded, color: AppColors.primaryDark, size: 44),
            ),
            const SizedBox(height: 18),
            Text(
              tr.get('payment_successful'),
              style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Text(
              tr.get('family_pass_activated_desc'),
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(fontSize: 13, color: Colors.grey, height: 1.4),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.textPrimary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  await _navigateToHomeAfterSubscription();
                },
                child: Text(
                  tr.get('start_watching_now'),
                  style: GoogleFonts.outfit(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _navigateToHomeAfterSubscription() async {
    final parentNotifier = ref.read(parentProvider.notifier);
    if (ref.read(parentProvider).children.isEmpty) {
      await parentNotifier.loadChildren(showLoading: false);
    }
    if (!mounted) return;
    final children = ref.read(parentProvider).children;
    if (children.length == 1) {
      await parentNotifier.selectActiveChild(children.first);
      if (!mounted) return;
      context.go('/kids-home');
    } else if (children.isEmpty) {
      context.go('/kids-home');
    } else {
      context.go('/select-child');
    }
  }

  @override
  Widget build(BuildContext context) {
    final subState = ref.watch(subscriptionProvider);
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final tr = ref.watch(appStringsProvider);

    final bg = isDark ? const Color(0xFF121212) : AppColors.background;
    final heroBg = isDark ? AppColors.primaryDarkContainer : AppColors.surfaceSubtle;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final subtextColor = isDark ? const Color(0xFFB0B0B0) : AppColors.textSecondary;

    final userSub = subState.subscription;
    final hasActive = userSub?.hasActiveSubscription ?? false;
    final daysRemaining = userSub?.daysRemaining ?? 0;

    // 1. IF ACTIVE: DO NOT SHOW PAYMENT SCREEN!
    if (hasActive) {
      return Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg,
          elevation: 0,
          centerTitle: true,
          title: Text(
            tr.get('family_pass'),
            style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.w800, color: textColor),
          ),
          actions: [
            TextButton.icon(
              onPressed: () => _confirmSwitchAccount(context, tr),
              icon: const Icon(Icons.logout_rounded, size: 16, color: AppColors.primaryDark),
              label: Text(
                tr.get('switch_account'),
                style: GoogleFonts.outfit(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.refresh_rounded, color: AppColors.primaryDark),
              onPressed: () => ref.read(subscriptionProvider.notifier).loadSubscriptionData(),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
            child: Column(
              children: [
                const Spacer(),
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.primary, width: 2),
                  ),
                  child: const Icon(Icons.verified_rounded, color: AppColors.primaryDark, size: 50),
                ),
                const SizedBox(height: 18),
                Text(
                  tr.get('active_family_pass'),
                  style: GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.w900, color: textColor),
                ),
                const SizedBox(height: 8),
                Text(
                  tr.get('active_family_pass_desc'),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(fontSize: 14, color: subtextColor, height: 1.4),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(
                    color: heroBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.timer_outlined, color: AppColors.primaryDark, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        tr.get('days_remaining_count', {'days': '$daysRemaining'}),
                        style: GoogleFonts.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.textPrimary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: _navigateToHomeAfterSubscription,
                    child: Text(
                      tr.get('watch_videos_now'),
                      style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        title: Text(tr.get('cancel_subscription_question')),
                        content: Text(
                          tr.get('cancel_subscription_period_desc'),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: Text(tr.get('keep_plan')),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(true),
                            child: Text(tr.get('cancel_action'), style: const TextStyle(color: Colors.red)),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await ref.read(subscriptionProvider.notifier).cancelSubscription();
                    }
                  },
                  child: Text(
                    tr.get('cancel_subscription'),
                    style: GoogleFonts.outfit(fontSize: 13, color: Colors.grey),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      );
    }

    // 2. UNPAID: ETHIOPIA & INTERNATIONAL RECEIPT VERIFICATION
    // Back gesture on unpaid payment screen logs out and returns to /login
    return PopScope<dynamic>(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic _) async {
        if (didPop) return;
        await ref.read(authProvider.notifier).logout();
        if (mounted && context.mounted) {
          context.go('/login');
        }
      },
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg,
          elevation: 0,
          automaticallyImplyLeading: false,
          centerTitle: true,
          title: Text(
            tr.get('family_pass'),
            style: GoogleFonts.outfit(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
          actions: [
            TextButton.icon(
              onPressed: () => _confirmSwitchAccount(context, tr),
              icon: const Icon(
                Icons.logout_rounded,
                size: 16,
                color: AppColors.primaryDark,
              ),
              label: Text(
                tr.get('switch_account'),
                style: GoogleFonts.outfit(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(
                Icons.refresh_rounded,
                color: AppColors.primaryDark,
              ),
              onPressed: () =>
                  ref.read(subscriptionProvider.notifier).loadSubscriptionData(),
            ),
          ],
        ),
        body: SafeArea(
          child: subState.isLoading
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                )
              : ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  children: [
                    ReceiptPaymentSection(
                      onVerifiedSuccess: () =>
                          _showCelebrationDialog(context, tr),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
        ),
      ),
    );
  }
}
