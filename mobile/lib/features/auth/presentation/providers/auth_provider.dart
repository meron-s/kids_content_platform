import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/localization/translations.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../data/models/user_model.dart';
import '../../../creator/presentation/providers/creator_provider.dart';
import '../../../parent/presentation/providers/parent_provider.dart';
import '../../../shop/presentation/providers/shop_provider.dart';
import '../../../subscription/presentation/providers/subscription_provider.dart';

class AuthState {
  final UserModel? user;
  final bool isLoading;
  final String? errorMessage;
  final bool isAuthenticated;
  final bool isInitialized;

  const AuthState({
    this.user,
    this.isLoading = false,
    this.errorMessage,
    this.isAuthenticated = false,
    this.isInitialized = false,
  });

  AuthState copyWith({
    UserModel? user,
    bool? isLoading,
    String? errorMessage,
    bool? isAuthenticated,
    bool? isInitialized,
  }) {
    return AuthState(
      user: user ?? this.user,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      isInitialized: isInitialized ?? this.isInitialized,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final Ref _ref;
  final Completer<void> _initCompleter = Completer<void>();

  Future<void> get initialized => _initCompleter.future;

  AuthNotifier(this._ref) : super(const AuthState()) {
    checkInitialAuth();
  }

  Future<void> _resetAllUserData() async {
    final prefs = _ref.read(preferencesServiceProvider);
    await prefs.clearUserSessionData();
    if (_ref.exists(parentProvider)) {
      _ref.read(parentProvider.notifier).reset();
    }
    if (_ref.exists(subscriptionProvider)) {
      _ref.read(subscriptionProvider.notifier).reset();
    }
    if (_ref.exists(creatorProvider)) {
      _ref.read(creatorProvider.notifier).reset();
    }
    if (_ref.exists(shopProvider)) {
      _ref.read(shopProvider.notifier).reset();
    }
  }

  bool _isBlockedAdminRole(String? role) {
    final normalized = (role ?? '').toUpperCase();
    return normalized == 'ADMIN' ||
        normalized == 'SUPER_ADMIN' ||
        normalized == 'MODERATOR';
  }

  Future<void> checkInitialAuth() async {
    final storage = _ref.read(secureStorageProvider);
    try {
      final token = await storage.getAccessToken();
      final refreshToken = await storage.getRefreshToken();
      final cachedUserRaw = await storage.getUserJson();

      UserModel? cachedUser;
      if (cachedUserRaw != null && cachedUserRaw.isNotEmpty) {
        try {
          cachedUser = UserModel.fromJson(
            jsonDecode(cachedUserRaw) as Map<String, dynamic>,
          );
        } catch (_) {}
      }

      final hasSession = (token != null && token.isNotEmpty) ||
          (refreshToken != null && refreshToken.isNotEmpty);

      if (!hasSession) {
        state = const AuthState(isAuthenticated: false, isInitialized: true);
        return;
      }

      if (cachedUser != null && _isBlockedAdminRole(cachedUser.role)) {
        await storage.clearAuth();
        await _resetAllUserData();
        state = const AuthState(isAuthenticated: false, isInitialized: true);
        return;
      }

      // Restore cached session immediately so parents stay logged in across restarts
      if (cachedUser != null) {
        state = state.copyWith(
          user: cachedUser,
          isAuthenticated: true,
          isInitialized: true,
        );
      }

      try {
        final repo = _ref.read(authRepositoryProvider);
        final user = await repo.getMe();
        if (!mounted) return;
        if (_isBlockedAdminRole(user.role)) {
          await storage.clearAuth();
          await _resetAllUserData();
          if (!mounted) return;
          state = const AuthState(isAuthenticated: false, isInitialized: true);
          return;
        }
        if (user.role == 'PARENT') {
          await Future.wait([
            _ref.read(parentProvider.notifier).loadChildren(showLoading: false),
            _ref.read(subscriptionProvider.notifier).loadSubscriptionData(),
          ]);
        } else if (user.role == 'CREATOR') {
          await _ref.read(creatorProvider.notifier).loadCreatorData();
        }
        if (!mounted) return;
        state = state.copyWith(
          user: user,
          isAuthenticated: true,
          isInitialized: true,
        );
      } catch (e) {
        if (!mounted) return;
        final isExplicitUnauthorized =
            e is ApiException && (e.statusCode == 401 || e.statusCode == 403);
        if (isExplicitUnauthorized || cachedUser == null) {
          if (isExplicitUnauthorized) {
            await storage.clearAuth();
            await _resetAllUserData();
          }
          if (!mounted) return;
          state = const AuthState(isAuthenticated: false, isInitialized: true);
        } else {
          // Transient offline/timeout/5xx error: preserve cached authenticated session
          if (cachedUser.role == 'PARENT') {
            _ref.read(parentProvider.notifier).loadChildren(showLoading: false);
            _ref.read(subscriptionProvider.notifier).loadSubscriptionData();
          } else if (cachedUser.role == 'CREATOR') {
            _ref.read(creatorProvider.notifier).loadCreatorData();
          }
        }
      }
    } finally {
      if (!_initCompleter.isCompleted) {
        _initCompleter.complete();
      }
    }
  }

  Future<bool> login({
    required String identifier,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _resetAllUserData();
      final repo = _ref.read(authRepositoryProvider);
      final result = await repo.login(identifier: identifier, password: password);
      if (_isBlockedAdminRole(result.user.role)) {
        await _ref.read(secureStorageProvider).clearAuth();
        await _resetAllUserData();
        final tr = _ref.read(appStringsProvider);
        state = state.copyWith(
          isLoading: false,
          isAuthenticated: false,
          errorMessage: tr.get('admin_mobile_login_blocked'),
        );
        return false;
      }
      state = state.copyWith(user: result.user);
      if (result.user.role == 'PARENT') {
        await Future.wait([
          _ref.read(parentProvider.notifier).loadChildren(showLoading: false),
          _ref.read(subscriptionProvider.notifier).loadSubscriptionData(),
        ]);
      } else if (result.user.role == 'CREATOR') {
        await _ref.read(creatorProvider.notifier).loadCreatorData();
      }
      state = state.copyWith(
        isLoading: false,
        user: result.user,
        isAuthenticated: true,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiException.extractMessage(e),
      );
      return false;
    }
  }

  Future<bool> registerParent({
    required String fullName,
    String? email,
    String? phone,
    required String password,
    String? parentPin,
    String preferredLang = 'am',
    String? childNickname,
    String? childAvatarUrl,
    String? childAgeBand,
    int? dailyLimitMin,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _resetAllUserData();
      final repo = _ref.read(authRepositoryProvider);
      final result = await repo.registerParent(
        fullName: fullName,
        email: email,
        phone: phone,
        password: password,
        parentPin: parentPin ?? password,
        preferredLang: preferredLang,
        childNickname: childNickname,
        childAvatarUrl: childAvatarUrl,
        childAgeBand: childAgeBand,
        dailyLimitMin: dailyLimitMin,
      );
      state = state.copyWith(user: result.user);
      await Future.wait([
        _ref.read(parentProvider.notifier).loadChildren(showLoading: false),
        _ref.read(subscriptionProvider.notifier).loadSubscriptionData(),
      ]);
      state = state.copyWith(
        isLoading: false,
        user: result.user,
        isAuthenticated: true,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiException.extractMessage(e),
      );
      return false;
    }
  }

  Future<bool> registerCreator({
    required String displayName,
    required String email,
    String? phone,
    required String password,
    String? bio,
    String? paymentPref,
    String? paymentAccount,
    String? paymentPhone,
    String? paymentName,
    String? telebirrAccountName,
    String? cbeAccountName,
    String? kycDocumentType,
    String? kycMediaData,
    String? kycContentType,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _resetAllUserData();
      final repo = _ref.read(authRepositoryProvider);
      final result = await repo.registerCreator(
        displayName: displayName,
        email: email,
        phone: phone,
        password: password,
        bio: bio,
        paymentPref: paymentPref,
        paymentAccount: paymentAccount,
        paymentPhone: paymentPhone,
        paymentName: paymentName,
        telebirrAccountName: telebirrAccountName,
        cbeAccountName: cbeAccountName,
        kycDocumentType: kycDocumentType,
        kycMediaData: kycMediaData,
        kycContentType: kycContentType,
      );
      state = state.copyWith(
        isLoading: false,
        user: result.user,
        isAuthenticated: true,
      );
      await _ref.read(creatorProvider.notifier).loadCreatorData();
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiException.extractMessage(e),
      );
      return false;
    }
  }

  Future<void> logout() async {
    final repo = _ref.read(authRepositoryProvider);
    await repo.logout();
    await _resetAllUserData();
    state = const AuthState(isAuthenticated: false);
  }

  Future<void> handleSessionExpired() async {
    final storage = _ref.read(secureStorageProvider);
    await storage.clearAuth();
    await _resetAllUserData();
    state = const AuthState(isAuthenticated: false);
  }

  void clearError() {
    state = state.copyWith(errorMessage: null);
  }

  void updateAvatarUrl(String avatarUrl) {
    if (state.user != null) {
      state = state.copyWith(
        user: state.user!.copyWith(avatarUrl: avatarUrl),
      );
    }
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref);
});
