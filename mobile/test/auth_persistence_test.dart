import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ethio_kids_app/core/network/api_client.dart';
import 'package:ethio_kids_app/core/network/api_exceptions.dart';
import 'package:ethio_kids_app/core/providers/core_providers.dart';
import 'package:ethio_kids_app/core/storage/preferences_service.dart';
import 'package:ethio_kids_app/core/storage/secure_storage_service.dart';
import 'package:ethio_kids_app/features/auth/data/auth_repository.dart';
import 'package:ethio_kids_app/features/auth/data/models/auth_tokens_model.dart';
import 'package:ethio_kids_app/features/auth/data/models/user_model.dart';
import 'package:ethio_kids_app/features/auth/presentation/providers/auth_provider.dart';
import 'package:ethio_kids_app/features/parent/data/models/child_profile_model.dart';
import 'package:ethio_kids_app/features/parent/data/parent_repository.dart';
import 'package:ethio_kids_app/features/subscription/data/models/subscription_model.dart';
import 'package:ethio_kids_app/features/subscription/data/subscription_repository.dart';

class _InMemorySecureStorage extends SecureStorageService {
  final Map<String, String> _mem = {};
  bool clearCalled = false;

  _InMemorySecureStorage([Map<String, String>? seed]) : super(null) {
    if (seed != null) _mem.addAll(seed);
  }

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _mem['access'] = accessToken;
    _mem['refresh'] = refreshToken;
  }

  @override
  Future<String?> getAccessToken() async => _mem['access'];

  @override
  Future<String?> getRefreshToken() async => _mem['refresh'];

  @override
  Future<void> saveUserJson(String userJson) async {
    _mem['user'] = userJson;
  }

  @override
  Future<String?> getUserJson() async => _mem['user'];

  @override
  Future<void> clearAuth() async {
    clearCalled = true;
    _mem.clear();
  }
}

class _FakeAuthRepo extends AuthRepository {
  final Future<UserModel> Function() onGetMe;
  _FakeAuthRepo(SecureStorageService storage, this.onGetMe)
      : super(ApiClient(secureStorage: storage, preferencesService: _DummyPrefs()), storage);

  @override
  Future<UserModel> getMe() => onGetMe();

  @override
  Future<({UserModel user, AuthTokensModel tokens})> login({
    required String identifier,
    required String password,
  }) async {
    throw UnimplementedError();
  }
}

class _DummyPrefs extends PreferencesService {
  _DummyPrefs() : super(_FakeSharedPreferences());
}

class _FakeSharedPreferences implements SharedPreferences {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeParentRepo extends ParentRepository {
  _FakeParentRepo(SecureStorageService storage)
      : super(ApiClient(secureStorage: storage, preferencesService: _DummyPrefs()));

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
  _FakeSubRepo(SecureStorageService storage)
      : super(ApiClient(secureStorage: storage, preferencesService: _DummyPrefs()));

  @override
  Future<({List<SubscriptionPlanModel> plans, String detectedCountry, bool isEthiopia})> getPlans() async =>
      (plans: <SubscriptionPlanModel>[], detectedCountry: 'ET', isEthiopia: true);

  @override
  Future<UserSubscriptionModel?> getMySubscription() async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('keeps parent logged in from secure local storage when getMe fails with network error', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.init();

    final cachedUser = jsonEncode({
      'id': 'parent-user-1',
      'email': '',
      'phone': '+251911223344',
      'role': 'PARENT',
      'status': 'ACTIVE',
      'fullName': 'Abebe Bikila',
    });

    final storage = _InMemorySecureStorage({
      'access': 'tok-123',
      'refresh': 'ref-456',
      'user': cachedUser,
    });

    final container = ProviderContainer(
      overrides: [
        preferencesServiceProvider.overrideWithValue(prefs),
        secureStorageProvider.overrideWithValue(storage),
        authRepositoryProvider.overrideWithValue(
          _FakeAuthRepo(storage, () async {
            throw ApiException(message: 'Connection timed out.');
          }),
        ),
        parentRepositoryProvider.overrideWithValue(_FakeParentRepo(storage)),
        subscriptionRepositoryProvider.overrideWithValue(_FakeSubRepo(storage)),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(authProvider.notifier);
    await notifier.initialized;

    final state = container.read(authProvider);
    expect(state.isAuthenticated, isTrue);
    expect(state.user?.fullName, 'Abebe Bikila');
    expect(storage.clearCalled, isFalse);
  });

  test('clears auth and logs out only when getMe returns explicit 401 unauthorized', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.init();

    final cachedUser = jsonEncode({
      'id': 'parent-user-1',
      'email': '',
      'phone': '+251911223344',
      'role': 'PARENT',
      'status': 'ACTIVE',
      'fullName': 'Abebe Bikila',
    });

    final storage = _InMemorySecureStorage({
      'access': 'tok-expired',
      'refresh': 'ref-expired',
      'user': cachedUser,
    });

    final container = ProviderContainer(
      overrides: [
        preferencesServiceProvider.overrideWithValue(prefs),
        secureStorageProvider.overrideWithValue(storage),
        authRepositoryProvider.overrideWithValue(
          _FakeAuthRepo(storage, () async {
            throw ApiException(message: 'Unauthorized', statusCode: 401);
          }),
        ),
        parentRepositoryProvider.overrideWithValue(_FakeParentRepo(storage)),
        subscriptionRepositoryProvider.overrideWithValue(_FakeSubRepo(storage)),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(authProvider.notifier);
    await notifier.initialized;

    final state = container.read(authProvider);
    expect(state.isAuthenticated, isFalse);
    expect(storage.clearCalled, isTrue);
  });
}
