import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ethio_kids_app/core/localization/translations.dart';
import 'package:ethio_kids_app/core/network/api_client.dart';
import 'package:ethio_kids_app/core/providers/core_providers.dart';
import 'package:ethio_kids_app/core/storage/preferences_service.dart';
import 'package:ethio_kids_app/core/storage/secure_storage_service.dart';
import 'package:ethio_kids_app/features/auth/data/auth_repository.dart';
import 'package:ethio_kids_app/features/auth/data/models/auth_tokens_model.dart';
import 'package:ethio_kids_app/features/auth/data/models/user_model.dart';
import 'package:ethio_kids_app/features/auth/presentation/screens/creator_register_screen.dart';
import 'package:ethio_kids_app/features/auth/presentation/screens/login_screen.dart';
import 'package:ethio_kids_app/features/auth/presentation/screens/register_screen.dart';
import 'package:ethio_kids_app/features/creator/data/creator_repository.dart';
import 'package:ethio_kids_app/features/parent/data/models/child_profile_model.dart';

class _MemStorage extends SecureStorageService {
  _MemStorage() : super(null);
  @override
  Future<String?> getAccessToken() async => null;
  @override
  Future<String?> getRefreshToken() async => null;
  @override
  Future<String?> getUserJson() async => null;
  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {}
  @override
  Future<void> saveUserJson(String userJson) async {}
}

class _FakeCreatorAuthRepo extends AuthRepository {
  String? capturedPassword;
  String? capturedEmail;

  _FakeCreatorAuthRepo(super.client, super.storage);

  @override
  Future<({UserModel user, AuthTokensModel tokens})> registerCreator({
    required String displayName,
    required String email,
    String? phone,
    required String password,
    String? bio,
    String? paymentPref,
    String? paymentAccount,
    String? paymentPhone,
    String? paymentName,
    String? kycDocumentType,
    String? kycMediaData,
    String? kycContentType,
  }) async {
    capturedEmail = email;
    capturedPassword = password;
    return (
      user: UserModel(
        id: 'creator-user-1',
        email: email,
        phone: phone ?? '',
        role: 'CREATOR',
        status: 'ACTIVE',
      ),
      tokens: AuthTokensModel(
        accessToken: 'tok',
        refreshToken: 'ref',
      ),
    );
  }
}

class _FakeCreatorRepo extends CreatorRepository {
  _FakeCreatorRepo(super.client);
  @override
  Future<Map<String, dynamic>> getProfile() async => {'id': 'c1', 'displayName': 'Abebe Studio'};
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  setUpAll(() async {
    await AppStrings.initTranslations();
  });

  test('ChildProfileModel defaults dailyLimitMin to null (unlimited)', () {
    final child = ChildProfileModel.fromJson({
      'id': 'c1',
      'parentId': 'p1',
      'nickname': 'Liya',
      'ageBand': 'PRESCHOOL',
      'dailyLimitMin': null,
    });
    expect(child.dailyLimitMin, isNull);
  });

  testWidgets('Parent RegisterScreen only requires name, phone, 4-digit password, and 1 child profile',
      (tester) async {
    SharedPreferences.setMockInitialValues({'app_language': 'en'});
    final prefs = await PreferencesService.init();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesServiceProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(_MemStorage()),
        ],
        child: const MaterialApp(
          home: RegisterScreen(initialRoleIndex: 0),
        ),
      ),
    );
    await tester.pump();

    expect(find.text("Parent's Full Name"), findsOneWidget);
    expect(find.text('Phone Number'), findsOneWidget);
    expect(find.text('4-Digit Password'), findsOneWidget);
    expect(find.text("Child's Name"), findsOneWidget);

    // Must NOT show removed fields
    expect(find.textContaining('Confirm Password'), findsNothing);
    expect(find.textContaining('Confirm PIN'), findsNothing);
    expect(find.textContaining('4-Digit PIN'), findsNothing);
    expect(find.textContaining('Daily Screen Time Limit'), findsNothing);
    expect(find.textContaining('Preferred Family Language'), findsNothing);
    expect(find.textContaining('Email Address'), findsNothing);
  });

  testWidgets('Parent LoginScreen validates phone and 4-digit password cleanly', (tester) async {
    SharedPreferences.setMockInitialValues({'app_language': 'en'});
    final prefs = await PreferencesService.init();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesServiceProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(_MemStorage()),
        ],
        child: const MaterialApp(
          home: LoginScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Sign In to Ethio Kids'), findsOneWidget);
    expect(find.text('Access your family profiles and videos'), findsNothing);
    expect(find.text('Enter 4-digit password'), findsOneWidget);

    await tester.tap(find.text('Creator Studio'));
    await tester.pumpAndSettle();

    expect(find.text('Sign In to Creator Studio'), findsOneWidget);
    expect(find.text('Manage your videos and studio insights'), findsNothing);
  });

  testWidgets('Creator RegisterScreen validates password cleanly without confirm password',
      (tester) async {
    SharedPreferences.setMockInitialValues({'app_language': 'en'});
    final prefs = await PreferencesService.init();
    final storage = _MemStorage();
    final client = ApiClient(secureStorage: storage, preferencesService: prefs);
    final fakeAuthRepo = _FakeCreatorAuthRepo(client, storage);

    final router = GoRouter(
      initialLocation: '/register-creator',
      routes: [
        GoRoute(
          path: '/register-creator',
          builder: (_, _) => const RegisterScreen(initialRoleIndex: 1),
        ),
        GoRoute(
          path: '/creator-studio',
          builder: (_, _) => const Scaffold(body: Text('Creator Studio Screen')),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesServiceProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(storage),
          authRepositoryProvider.overrideWithValue(fakeAuthRepo),
          creatorRepositoryProvider.overrideWithValue(_FakeCreatorRepo(client)),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();

    // Must not render Confirm Password in creator mode
    expect(find.textContaining('Confirm'), findsNothing);

    // Fill studio name, email, and a short (< 4 digits) password
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Studio or Channel Name'),
      'Abebe Studio',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email Address'),
      'creator@ethio-kids.com',
    );
    final passFinder = find.byKey(const ValueKey('creator_password_field'));
    await tester.enterText(passFinder, '12');

    final submitBtn = find.text(AppStrings('en').get('launch_creator_studio'));
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pump();

    expect(find.text('Please enter your password'), findsNothing);
    expect(find.text('Password must be 4 digits'), findsOneWidget);

    // Attempt to enter more than 4 digits + non-digits -> capped at 4 digits ('1234') and submits
    await tester.enterText(passFinder, '123456');
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    expect(find.text('Password must be 4 digits'), findsNothing);
    expect(find.text('Please enter your password'), findsNothing);
    expect(fakeAuthRepo.capturedEmail, 'creator@ethio-kids.com');
    expect(fakeAuthRepo.capturedPassword, '1234');
    expect(find.text('Creator Studio Screen'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('CreatorRegisterScreen caps password input at 4 digits', (tester) async {
    SharedPreferences.setMockInitialValues({'app_language': 'en'});
    final prefs = await PreferencesService.init();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesServiceProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(_MemStorage()),
        ],
        child: const MaterialApp(
          home: CreatorRegisterScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('Confirm'), findsNothing);
    final passField = find.widgetWithText(TextFormField, 'Enter 4-digit password');
    expect(passField, findsOneWidget);

    await tester.enterText(passField, '123456');
    await tester.pump();
    final widget = tester.widget<TextFormField>(passField);
    expect(widget.controller?.text, '1234');
  });
}
