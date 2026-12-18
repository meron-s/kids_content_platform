import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/models/subscription_model.dart';

class SubscriptionState {
  final List<SubscriptionPlanModel> plans;
  final UserSubscriptionModel? subscription;
  final PaymentAccountsModel paymentAccounts;
  final bool isLoading;
  final bool isInitialized;
  final bool isCheckingOut;
  final String? errorMessage;
  final String detectedCountry;
  final bool isEthiopia;

  const SubscriptionState({
    this.plans = const [],
    this.subscription,
    this.paymentAccounts = const PaymentAccountsModel(),
    this.isLoading = false,
    this.isInitialized = false,
    this.isCheckingOut = false,
    this.errorMessage,
    this.detectedCountry = 'ET',
    this.isEthiopia = true,
  });

  bool get hasActiveSubscription => subscription?.hasActiveSubscription ?? false;

  SubscriptionState copyWith({
    List<SubscriptionPlanModel>? plans,
    UserSubscriptionModel? subscription,
    bool clearSubscription = false,
    PaymentAccountsModel? paymentAccounts,
    bool? isLoading,
    bool? isInitialized,
    bool? isCheckingOut,
    String? errorMessage,
    String? detectedCountry,
    bool? isEthiopia,
  }) {
    return SubscriptionState(
      plans: plans ?? this.plans,
      subscription: clearSubscription ? null : (subscription ?? this.subscription),
      paymentAccounts: paymentAccounts ?? this.paymentAccounts,
      isLoading: isLoading ?? this.isLoading,
      isInitialized: isInitialized ?? this.isInitialized,
      isCheckingOut: isCheckingOut ?? this.isCheckingOut,
      errorMessage: errorMessage,
      detectedCountry: detectedCountry ?? this.detectedCountry,
      isEthiopia: isEthiopia ?? this.isEthiopia,
    );
  }
}

class SubscriptionNotifier extends StateNotifier<SubscriptionState> {
  final Ref _ref;
  Future<void>? _inFlightLoad;

  SubscriptionNotifier(this._ref) : super(_buildInitialState(_ref));

  static SubscriptionState _buildInitialState(Ref ref) {
    try {
      final authUser = ref.read(authProvider).user;
      final prefs = ref.read(preferencesServiceProvider);
      final cached = authUser != null ? prefs.getCachedSubscription(authUser.id) : null;
      if (cached != null && cached['isActive'] == true) {
        final sub = UserSubscriptionModel(
          id: 'offline_cached',
          planName: cached['planName'] as String? ?? 'Family Pass',
          slug: 'monthly',
          interval: 'MONTHLY',
          priceEtb: 99.0,
          status: 'ACTIVE',
          daysRemaining: (cached['daysRemaining'] as int? ?? 30) > 0
              ? (cached['daysRemaining'] as int)
              : 30,
          hasActiveSubscription: true,
        );
        return SubscriptionState(
          subscription: sub,
          isInitialized: true,
          isLoading: false,
        );
      }
    } catch (_) {}
    return const SubscriptionState(isLoading: true, isInitialized: false);
  }

  void reset() {
    _inFlightLoad = null;
    state = const SubscriptionState();
  }

  Future<void> loadSubscriptionData() {
    if (_inFlightLoad != null) return _inFlightLoad!;
    final future = _performLoadSubscriptionData();
    _inFlightLoad = future;
    future.whenComplete(() {
      if (_inFlightLoad == future) {
        _inFlightLoad = null;
      }
    });
    return future;
  }

  Future<void> _performLoadSubscriptionData() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final repo = _ref.read(subscriptionRepositoryProvider);
      final results = await Future.wait([
        repo.getPlans(),
        repo.getMySubscription(),
        repo.getPaymentAccounts().catchError((_) => const PaymentAccountsModel()),
      ]);
      if (!mounted) return;

      final plansResult = results[0] as ({List<SubscriptionPlanModel> plans, String detectedCountry, bool isEthiopia});
      final plans = plansResult.plans;
      final currentSub = results[1] as UserSubscriptionModel?;
      final accounts = results[2] as PaymentAccountsModel;

      final authUser = _ref.read(authProvider).user;
      final prefs = _ref.read(preferencesServiceProvider);

      if (authUser != null && currentSub != null && currentSub.hasActiveSubscription) {
        await prefs.setCachedSubscription(
          userId: authUser.id,
          isActive: true,
          planName: currentSub.planName,
          daysRemaining: currentSub.daysRemaining > 0 ? currentSub.daysRemaining : 30,
        );
      } else {
        await prefs.clearCachedSubscription();
      }
      if (!mounted) return;

      state = state.copyWith(
        isLoading: false,
        isInitialized: true,
        plans: plans,
        subscription: currentSub,
        clearSubscription: currentSub == null,
        paymentAccounts: accounts,
        detectedCountry: plansResult.detectedCountry,
        isEthiopia: plansResult.isEthiopia,
      );
    } catch (e) {
      if (!mounted) return;
      final authUser = _ref.read(authProvider).user;
      final prefs = _ref.read(preferencesServiceProvider);
      final cached = authUser != null ? prefs.getCachedSubscription(authUser.id) : null;
      if (state.subscription == null && cached != null && cached['isActive'] == true) {
        final fallbackSub = UserSubscriptionModel(
          id: 'offline_cached',
          planName: cached['planName'] as String? ?? 'Monthly Pass',
          slug: 'monthly',
          interval: 'MONTHLY',
          priceEtb: 99.0,
          status: 'ACTIVE',
          daysRemaining: cached['daysRemaining'] as int? ?? 30,
          hasActiveSubscription: true,
        );
        state = state.copyWith(
          isLoading: false,
          isInitialized: true,
          subscription: fallbackSub,
          errorMessage: null,
        );
      } else {
        state = state.copyWith(
          isLoading: false,
          isInitialized: true,
          errorMessage: ApiException.extractMessage(e),
        );
      }
    }
  }

  Future<({bool activated, bool pendingReview})> verifyReceiptAndActivate({
    required String planId,
    required String provider,
    required String imageBase64,
    required String planName,
    String? methodId,
    String? methodName,
  }) async {
    state = state.copyWith(isCheckingOut: true, errorMessage: null);
    try {
      final repo = _ref.read(subscriptionRepositoryProvider);
      final res = await repo.verifyReceiptPayment(
        planId: planId,
        provider: provider,
        imageBase64: imageBase64,
        methodId: methodId,
        methodName: methodName,
      );
      if (!mounted) return (activated: false, pendingReview: false);

      if (res.pendingAdminReview) {
        state = state.copyWith(isCheckingOut: false);
        return (activated: false, pendingReview: true);
      }

      final verifiedSub = res.subscription;
      if (verifiedSub != null && verifiedSub.hasActiveSubscription) {
        final authUser = _ref.read(authProvider).user;
        if (authUser != null) {
          final prefs = _ref.read(preferencesServiceProvider);
          await prefs.setCachedSubscription(
            userId: authUser.id,
            isActive: true,
            planName: verifiedSub.planName,
            daysRemaining: verifiedSub.daysRemaining > 0 ? verifiedSub.daysRemaining : 30,
          );
        }
        if (!mounted) return (activated: true, pendingReview: false);
        state = state.copyWith(
          isCheckingOut: false,
          isInitialized: true,
          subscription: verifiedSub,
        );
        return (activated: true, pendingReview: false);
      }

      await loadSubscriptionData();
      if (!mounted) return (activated: false, pendingReview: false);
      state = state.copyWith(isCheckingOut: false);
      return (activated: state.hasActiveSubscription, pendingReview: false);
    } catch (e) {
      if (!mounted) return (activated: false, pendingReview: false);
      state = state.copyWith(
        isCheckingOut: false,
        errorMessage: ApiException.extractMessage(e),
      );
      return (activated: false, pendingReview: false);
    }
  }

  /* Legacy Chapa & Stripe checkout methods commented out in favor of verifyReceiptAndActivate
  Future<Map<String, dynamic>?> createCheckout({
    required String planId,
    required String provider,
    double? priceEtb,
    double? priceUsd,
  }) async {
    state = state.copyWith(isCheckingOut: true, errorMessage: null);
    try {
      final repo = _ref.read(subscriptionRepositoryProvider);
      final result = await repo.createCheckout(
        planId: planId,
        provider: provider,
        priceEtb: priceEtb,
        priceUsd: priceUsd,
      );
      state = state.copyWith(isCheckingOut: false);
      return result;
    } catch (e) {
      state = state.copyWith(
        isCheckingOut: false,
        errorMessage: ApiException.extractMessage(e),
      );
      return null;
    }
  }

  Future<bool> confirmPaymentAndRefresh({
    required String provider,
    required String reference,
  }) async {
    try {
      final repo = _ref.read(subscriptionRepositoryProvider);
      final success = await repo.verifyPayment(reference, provider: provider);
      if (success) {
        await activateSubscriptionImmediately();
      }
      await loadSubscriptionData();
      return success || state.hasActiveSubscription;
    } catch (e) {
      await loadSubscriptionData();
      return state.hasActiveSubscription;
    }
  }
  */

  Future<bool> cancelSubscription() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final repo = _ref.read(subscriptionRepositoryProvider);
      await repo.cancelSubscription();
      await loadSubscriptionData();
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiException.extractMessage(e),
      );
      return false;
    }
  }
}

final subscriptionProvider =
    StateNotifierProvider<SubscriptionNotifier, SubscriptionState>((ref) {
  return SubscriptionNotifier(ref);
});
