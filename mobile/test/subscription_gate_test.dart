import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ethio_kids_app/core/localization/translations.dart';
import 'package:ethio_kids_app/core/network/api_client.dart';
import 'package:ethio_kids_app/core/providers/core_providers.dart';
import 'package:ethio_kids_app/core/router/app_router.dart';
import 'package:ethio_kids_app/core/storage/preferences_service.dart';
import 'package:ethio_kids_app/core/storage/secure_storage_service.dart';
import 'package:ethio_kids_app/core/widgets/kid_button.dart';
import 'package:ethio_kids_app/features/auth/data/auth_repository.dart';
import 'package:ethio_kids_app/features/auth/data/models/auth_tokens_model.dart';
import 'package:ethio_kids_app/features/auth/data/models/user_model.dart';
import 'package:ethio_kids_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:ethio_kids_app/features/auth/presentation/screens/login_screen.dart';
import 'package:ethio_kids_app/features/auth/presentation/screens/register_screen.dart';
import 'package:ethio_kids_app/features/parent/data/models/child_profile_model.dart';
import 'package:ethio_kids_app/features/parent/data/parent_repository.dart';
import 'package:ethio_kids_app/features/subscription/data/models/subscription_model.dart';
import 'package:ethio_kids_app/features/subscription/data/subscription_repository.dart';
import 'package:ethio_kids_app/features/video/data/video_repository.dart';

class _MemStorage extends SecureStorageService {
  final Map<String, String> _mem = {};
  _MemStorage([Map<String, String>? seed]) : super(null) {
    if (seed != null) _mem.addAll(seed);
  }
  @override
  Future<String?> getAccessToken() async => _mem['access'];
  @override
  Future<String?> getRefreshToken() async => _mem['refresh'];
  @override
  Future<String?> getUserJson() async => _mem['user'];
  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _mem['access'] = accessToken;
    _mem['refresh'] = refreshToken;
  }

  @override
  Future<void> saveUserJson(String userJson) async {
    _mem['user'] = userJson;
  }

  @override
  Future<void> clearAuth() async {
    _mem.clear();
  }
}

class _FakeAuthRepo extends AuthRepository {
  final UserModel? overrideUser;
  _FakeAuthRepo(super.client, super.storage, {this.overrideUser});

  static final _parentUser = UserModel(
    id: 'parent-1',
    email: '',
    phone: '+251911223344',
    role: 'PARENT',
    status: 'ACTIVE',
    fullName: 'Abebe Bikila',
  );

  UserModel get _effectiveUser => overrideUser ?? _parentUser;

  @override
  Future<UserModel> getMe() async => _effectiveUser;

  @override
  Future<({UserModel user, AuthTokensModel tokens})> login({
    required String identifier,
    required String password,
  }) async =>
      (
        user: _effectiveUser,
        tokens: AuthTokensModel(
          accessToken: 'tok-1',
          refreshToken: 'ref-1',
        ),
      );

  @override
  Future<({UserModel user, AuthTokensModel tokens})> registerParent({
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
  }) async =>
      (
        user: _parentUser,
        tokens: AuthTokensModel(
          accessToken: 'tok-1',
          refreshToken: 'ref-1',
        ),
      );
}

class _FakeParentRepo extends ParentRepository {
  _FakeParentRepo(super.client);
  @override
  Future<List<ChildProfileModel>> getChildren() async => [
        ChildProfileModel(
          id: 'child-1',
          parentId: 'parent-1',
          nickname: 'Liya',
          ageBand: 'PRESCHOOL',
          dailyLimitMin: null,
        ),
      ];
}

class _FakeSubRepo extends SubscriptionRepository {
  final bool hasActive;
  _FakeSubRepo(super.client, {required this.hasActive});

  @override
  Future<({List<SubscriptionPlanModel> plans, String detectedCountry, bool isEthiopia})>
      getPlans() async =>
          (plans: <SubscriptionPlanModel>[], detectedCountry: 'ET', isEthiopia: true);

  @override
  Future<PaymentAccountsModel> getPaymentAccounts() async =>
      const PaymentAccountsModel(
        telebirrAccount: '0911223344',
        telebirrAccountName: 'Ethio Kids PLC',
        cbeAccount: '1000123456789',
        cbeAccountName: 'Ethio Kids Bank',
        internationalAccounts: [
          InternationalPaymentAccountModel(
            id: 'intl-1',
            name: 'PayPal Global',
            accountNumber: 'billing@ethiokids.com',
            accountName: 'Ethio Kids LLC',
            instructions: 'Send payment screenshot for review',
          ),
        ],
      );

  @override
  Future<UserSubscriptionModel?> getMySubscription() async {
    if (!hasActive) return null;
    return UserSubscriptionModel(
      id: 'sub-1',
      planName: 'Family Pass',
      slug: 'monthly',
      interval: 'MONTHLY',
      priceEtb: 99.0,
      status: 'ACTIVE',
      daysRemaining: 30,
      hasActiveSubscription: true,
    );
  }
}

class _FakeVideoRepo extends VideoRepository {
  _FakeVideoRepo(super.client);
  @override
  Future<List<Map<String, dynamic>>> getCategories() async => const [];
  @override
  Future<List<Map<String, dynamic>>> getPublishedVideos({
    String? category,
    String? ageBand,
    String? search,
    String? videoType = 'LONG_FORM',
  }) async =>
      const [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  setUpAll(() async {
    await AppStrings.initTranslations();
  });

  testWidgets('Unsubscribed parent logging in is sent to subscription screen, not Home',
      (tester) async {
    SharedPreferences.setMockInitialValues({'app_language': 'en'});
    final prefs = await PreferencesService.init();
    final storage = _MemStorage();
    final client = ApiClient(secureStorage: storage, preferencesService: prefs);

    final router = GoRouter(
      initialLocation: '/login',
      routes: [
        GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
        GoRoute(
          path: '/subscription-pay',
          builder: (_, _) => const Scaffold(body: Text('Subscription Paywall Screen')),
        ),
        GoRoute(
          path: '/kids-home',
          builder: (_, _) => const Scaffold(body: Text('Kids Home Screen')),
        ),
        GoRoute(
          path: '/select-child',
          builder: (_, _) => const Scaffold(body: Text('Child Select Screen')),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesServiceProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(storage),
          authRepositoryProvider.overrideWithValue(_FakeAuthRepo(client, storage)),
          parentRepositoryProvider.overrideWithValue(_FakeParentRepo(client)),
          subscriptionRepositoryProvider.overrideWithValue(_FakeSubRepo(client, hasActive: false)),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Phone Number'),
      '0911223344',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Enter 4-digit password'),
      '1234',
    );
    final signInBtn = find.text('Sign In').last;
    await tester.ensureVisible(signInBtn);
    await tester.tap(signInBtn);
    await tester.pumpAndSettle();

    expect(find.text('Subscription Paywall Screen'), findsOneWidget);
    expect(find.text('Kids Home Screen'), findsNothing);
    expect(find.text('Child Select Screen'), findsNothing);
  });

  testWidgets('Newly registered unsubscribed parent is sent to subscription screen, not Home',
      (tester) async {
    SharedPreferences.setMockInitialValues({'app_language': 'en'});
    final prefs = await PreferencesService.init();
    final storage = _MemStorage();
    final client = ApiClient(secureStorage: storage, preferencesService: prefs);

    final router = GoRouter(
      initialLocation: '/register',
      routes: [
        GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
        GoRoute(
          path: '/subscription-pay',
          builder: (_, _) => const Scaffold(body: Text('Subscription Paywall Screen')),
        ),
        GoRoute(
          path: '/kids-home',
          builder: (_, _) => const Scaffold(body: Text('Kids Home Screen')),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesServiceProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(storage),
          authRepositoryProvider.overrideWithValue(_FakeAuthRepo(client, storage)),
          parentRepositoryProvider.overrideWithValue(_FakeParentRepo(client)),
          subscriptionRepositoryProvider.overrideWithValue(_FakeSubRepo(client, hasActive: false)),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();

    await tester.enterText(
      find.widgetWithText(TextFormField, "Parent's Full Name"),
      'Abebe Bikila',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Phone Number'),
      '0911223344',
    );
    await tester.enterText(
      find.byKey(const ValueKey('parent_password_field')),
      '1234',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, "Child's Name"),
      'Liya',
    );

    final submitBtn = find.widgetWithText(
      KidButton,
      AppStrings('en').get('create_account_btn'),
    );
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    expect(find.text('Subscription Paywall Screen'), findsOneWidget);
    expect(find.text('Kids Home Screen'), findsNothing);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('AppRouter and AppLoadingScreen block unsubscribed parent from Kids Home',
      (tester) async {
    SharedPreferences.setMockInitialValues({'app_language': 'en'});
    final prefs = await PreferencesService.init();
    final storage = _MemStorage({
      'access': 'tok-1',
      'refresh': 'ref-1',
      'user': jsonEncode(_FakeAuthRepo._parentUser.toJson()),
    });
    final client = ApiClient(secureStorage: storage, preferencesService: prefs);

    final container = ProviderContainer(
      overrides: [
        preferencesServiceProvider.overrideWithValue(prefs),
        secureStorageProvider.overrideWithValue(storage),
        authRepositoryProvider.overrideWithValue(_FakeAuthRepo(client, storage)),
        parentRepositoryProvider.overrideWithValue(_FakeParentRepo(client)),
        subscriptionRepositoryProvider.overrideWithValue(_FakeSubRepo(client, hasActive: false)),
        videoRepositoryProvider.overrideWithValue(_FakeVideoRepo(client)),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authProvider.notifier).initialized;
    final router = container.read(routerProvider);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );

    // Move past splash to loading screen and let initialization finish
    router.go('/loading');
    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pumpAndSettle();

    expect(router.routerDelegate.currentConfiguration.uri.path, '/subscription-pay');

    // No back arrow & PopScope(canPop: false) on unpaid SubscriptionScreen
    expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsNothing);
    final popScope = tester.widget<PopScope>(find.byType(PopScope).first);
    expect(popScope.canPop, isFalse);

    // Chapa & Stripe are disabled; Telebirr & CBE accounts + receipt upload are shown
    expect(find.textContaining('Chapa'), findsNothing);
    expect(find.textContaining('Stripe'), findsNothing);
    expect(find.text('Telebirr'), findsOneWidget);
    expect(find.text('CBE'), findsOneWidget);
    expect(find.text('0911223344'), findsOneWidget);
    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('Upload Payment Screenshot'), findsOneWidget);

    // Switching to CBE updates displayed account number to admin's CBE account
    final cbeTab = find.byKey(const ValueKey('payment_provider_CBE_BIRR'));
    await tester.ensureVisible(cbeTab);
    await tester.pumpAndSettle();
    await tester.tap(cbeTab);
    await tester.pumpAndSettle();
    expect(find.text('1000123456789'), findsOneWidget);
    expect(find.text('Ethio Kids Bank'), findsOneWidget);

    // Switching to International displays admin-configured international payment option
    final intlRegion = find.byKey(const ValueKey('payment_region_INTERNATIONAL'));
    await tester.ensureVisible(intlRegion);
    await tester.pumpAndSettle();
    await tester.tap(intlRegion);
    await tester.pumpAndSettle();
    expect(find.text('PayPal Global'), findsOneWidget);
    expect(find.text('billing@ethiokids.com'), findsOneWidget);
    expect(find.text('Ethio Kids LLC'), findsOneWidget);

    // Deep-link attempt to ANY app feature must stay blocked on /subscription-pay
    for (final blockedRoute in [
      '/kids-home',
      '/select-child',
      '/shorts',
      '/search',
      '/parent-dashboard',
      '/video-player',
    ]) {
      router.go(blockedRoute);
      await tester.pumpAndSettle();
      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        '/subscription-pay',
        reason: '$blockedRoute must be blocked without subscription',
      );
    }

    // Back gesture on unpaid /subscription-pay logs out and returns to /login
    popScope.onPopInvokedWithResult?.call(false, null);
    await tester.pumpAndSettle();
    expect(container.read(authProvider).isAuthenticated, isFalse);
    expect(router.routerDelegate.currentConfiguration.uri.path, '/login');
  });

  testWidgets('Admin account is blocked from entering the mobile app',
      (tester) async {
    SharedPreferences.setMockInitialValues({'app_language': 'en'});
    final prefs = await PreferencesService.init();
    final adminUser = UserModel(
      id: 'admin-1',
      email: 'admin@ethio.com',
      phone: '+251900000001',
      role: 'ADMIN',
      status: 'ACTIVE',
      fullName: 'Portal Admin',
    );
    final storage = _MemStorage({
      'access': 'tok-admin',
      'refresh': 'ref-admin',
      'user': jsonEncode(adminUser.toJson()),
    });
    final client = ApiClient(secureStorage: storage, preferencesService: prefs);

    final container = ProviderContainer(
      overrides: [
        preferencesServiceProvider.overrideWithValue(prefs),
        secureStorageProvider.overrideWithValue(storage),
        authRepositoryProvider.overrideWithValue(
          _FakeAuthRepo(client, storage, overrideUser: adminUser),
        ),
        parentRepositoryProvider.overrideWithValue(_FakeParentRepo(client)),
        subscriptionRepositoryProvider.overrideWithValue(_FakeSubRepo(client, hasActive: true)),
        videoRepositoryProvider.overrideWithValue(_FakeVideoRepo(client)),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authProvider.notifier).initialized;
    var authState = container.read(authProvider);
    expect(authState.isAuthenticated, isFalse);
    expect(await storage.getAccessToken(), isNull);

    final loggedIn = await container.read(authProvider.notifier).login(
          identifier: '+251900000001',
          password: '1234',
        );
    authState = container.read(authProvider);
    expect(loggedIn, isFalse);
    expect(authState.isAuthenticated, isFalse);
    expect(authState.errorMessage, isNotEmpty);
  });

  testWidgets('Subscribed parent enters Kids Home past AppLoadingScreen cleanly',
      (tester) async {
    SharedPreferences.setMockInitialValues({'app_language': 'en'});
    final prefs = await PreferencesService.init();
    final storage = _MemStorage({
      'access': 'tok-1',
      'refresh': 'ref-1',
      'user': jsonEncode(_FakeAuthRepo._parentUser.toJson()),
    });
    final client = ApiClient(secureStorage: storage, preferencesService: prefs);

    final container = ProviderContainer(
      overrides: [
        preferencesServiceProvider.overrideWithValue(prefs),
        secureStorageProvider.overrideWithValue(storage),
        authRepositoryProvider.overrideWithValue(_FakeAuthRepo(client, storage)),
        parentRepositoryProvider.overrideWithValue(_FakeParentRepo(client)),
        subscriptionRepositoryProvider.overrideWithValue(_FakeSubRepo(client, hasActive: true)),
        videoRepositoryProvider.overrideWithValue(_FakeVideoRepo(client)),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authProvider.notifier).initialized;
    final router = container.read(routerProvider);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );

    router.go('/loading');
    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pumpAndSettle();

    expect(router.routerDelegate.currentConfiguration.uri.path, '/kids-home');
  });
}
