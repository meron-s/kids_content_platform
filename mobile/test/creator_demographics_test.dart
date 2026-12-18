import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ethio_kids_app/core/localization/translations.dart';
import 'package:ethio_kids_app/core/network/api_client.dart';
import 'package:ethio_kids_app/core/providers/core_providers.dart';
import 'package:ethio_kids_app/core/storage/preferences_service.dart';
import 'package:ethio_kids_app/core/storage/secure_storage_service.dart';
import 'package:ethio_kids_app/features/creator/data/creator_repository.dart';
import 'package:ethio_kids_app/features/creator/data/models/creator_ledger_model.dart';
import 'package:ethio_kids_app/features/creator/data/models/creator_notification_model.dart';
import 'package:ethio_kids_app/features/creator/data/models/creator_verification_model.dart';
import 'package:ethio_kids_app/features/creator/data/models/creator_video_model.dart';
import 'package:ethio_kids_app/features/creator/presentation/screens/creator_studio_screen.dart';

class _MemStorage extends SecureStorageService {
  _MemStorage() : super(null);
  @override
  Future<String?> getAccessToken() async => null;
  @override
  Future<String?> getRefreshToken() async => null;
  @override
  Future<String?> getUserJson() async => null;
}

class _StubCreatorRepository extends CreatorRepository {
  final Map<String, dynamic> stubProfile;

  _StubCreatorRepository(super.client, this.stubProfile);

  @override
  Future<Map<String, dynamic>> getProfile() async => stubProfile;

  @override
  Future<List<CreatorVideoModel>> getVideos({String? status}) async => const [];

  @override
  Future<CreatorVerificationStatusModel> getVerificationStatus() async =>
      const CreatorVerificationStatusModel(
        creatorId: 'c1',
        displayName: 'Abebe Studio',
        status: 'APPROVED',
        isVerified: true,
        hasGovId: true,
        canSubmit: false,
      );

  @override
  Future<CreatorBalanceModel> getBalance() async => const CreatorBalanceModel(
        currentBalance: 0,
        totalEarnings: 0,
        totalWithdrawn: 0,
        pendingWithdrawals: 0,
      );

  @override
  Future<List<CreatorWithdrawalModel>> getPayouts() async => const [];

  @override
  Future<({List<AppNotificationModel> items, int unreadCount})> getNotifications({
    int limit = 30,
  }) async =>
      (items: const <AppNotificationModel>[], unreadCount: 0);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  setUpAll(() async {
    await AppStrings.initTranslations();
  });

  testWidgets(
      'Creator Studio renders Audience Demographics breakdown with age groups and languages',
      (tester) async {
    SharedPreferences.setMockInitialValues({'app_language': 'en'});
    final prefs = await PreferencesService.init();
    final storage = _MemStorage();
    final client = ApiClient(secureStorage: storage, preferencesService: prefs);

    final fakeRepo = _StubCreatorRepository(client, {
      'id': 'c1',
      'displayName': 'Abebe Studio',
      'status': 'APPROVED',
      'paymentPref': 'TELEBIRR',
      'paymentPhone': '0911223344',
      'telebirrAccountName': 'Abebe Telebirr',
      'paymentAccount': '1000123456789',
      'cbeAccountName': 'Tigist CBE',
      'stats': {
        'totalVideos': 4,
        'publishedVideos': 2,
        'pendingReviewVideos': 1,
        'totalViews': 100,
        'totalLikes': 24,
        'totalWatchMinutes': 40,
        'audienceDemographics': {
          'ageBands': {
            'TODDLER': 10,
            'PRESCHOOL': 50,
            'SCHOOL_AGE': 30,
            'PRE_TEEN': 10,
          },
          'languages': {
            'am': 70,
            'om': 30,
            'ti': 0,
            'en': 0,
          },
        },
      },
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesServiceProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(storage),
          creatorRepositoryProvider.overrideWithValue(fakeRepo),
        ],
        child: const MaterialApp(
          home: CreatorStudioScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tab 0 is now Upload (first tab)
    expect(find.text('Choose Video File'), findsOneWidget);

    // Switch to Studio tab (tab 1): Audience Demographics & Content Pipeline moved to Stats screen
    await tester.tap(find.text('Studio'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('audience_demographics_card')), findsNothing);
    expect(find.byKey(const ValueKey('content_pipeline_card')), findsNothing);

    // Tap top Stats button in Studio to open Stats screen
    final statsBtn = find.byKey(const ValueKey('studio_top_stats_btn'));
    expect(statsBtn, findsOneWidget);
    await tester.tap(statsBtn);
    await tester.pumpAndSettle();

    final demographicsCard = find.byKey(const ValueKey('audience_demographics_card'));
    await tester.ensureVisible(demographicsCard);
    await tester.pumpAndSettle();

    expect(demographicsCard, findsOneWidget);
    expect(
      find.descendant(of: demographicsCard, matching: find.text('Audience Demographics')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: demographicsCard, matching: find.text('100 Views')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: demographicsCard, matching: find.text('50')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: demographicsCard, matching: find.text('50%')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: demographicsCard, matching: find.text('30%')),
      findsNWidgets(2),
    );
    expect(
      find.descendant(of: demographicsCard, matching: find.text('10%')),
      findsNWidgets(2),
    );
    expect(
      find.descendant(of: demographicsCard, matching: find.text('Language')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: demographicsCard, matching: find.text('Amharic')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: demographicsCard, matching: find.text('70%')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: demographicsCard, matching: find.text('Afaan Oromoo')),
      findsOneWidget,
    );

    final pipelineCard = find.byKey(const ValueKey('content_pipeline_card'));
    await tester.ensureVisible(pipelineCard);
    await tester.pumpAndSettle();

    expect(pipelineCard, findsOneWidget);
    expect(
      find.descendant(of: pipelineCard, matching: find.text('Content Pipeline')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: pipelineCard, matching: find.text('4 Videos')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: pipelineCard, matching: find.text('50%')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: pipelineCard, matching: find.text('25%')),
      findsNWidgets(2),
    );

    // Pop Stats screen and verify Profile -> Account Info collects all details in one sheet
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    final accInfoItem = find.byKey(const ValueKey('creator_account_info_item'));
    await tester.ensureVisible(accInfoItem);
    await tester.tap(accInfoItem);
    await tester.pumpAndSettle();
    final infoSheet = find.byType(DraggableScrollableSheet);
    expect(infoSheet, findsOneWidget);
    expect(
      find.descendant(of: infoSheet, matching: find.text('Account Information')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: infoSheet, matching: find.text('Channel Handle')),
      findsOneWidget,
    );
    final infoList = find.descendant(
      of: infoSheet,
      matching: find.byType(ListView),
    );
    await tester.drag(infoList, const Offset(0, -350));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: infoSheet, matching: find.text('Telebirr')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: infoSheet, matching: find.text('Abebe Telebirr')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: infoSheet, matching: find.text('CBE')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: infoSheet, matching: find.text('Tigist CBE')),
      findsOneWidget,
    );
    await tester.tap(find.descendant(of: infoSheet, matching: find.byIcon(Icons.close_rounded)));
    await tester.pumpAndSettle();

    final editPayoutItem = find.text('Edit Profile & Payout');
    await tester.ensureVisible(editPayoutItem);
    await tester.tap(editPayoutItem);
    await tester.pumpAndSettle();
    expect(find.text('Telebirr Number'), findsOneWidget);
    expect(find.text('Telebirr Account Holder Name'), findsOneWidget);
    expect(find.text('CBE Account Number'), findsOneWidget);
    expect(find.text('CBE Account Holder Name'), findsOneWidget);
  });

  testWidgets('Creator Studio shows clean empty state when no demographic views exist',
      (tester) async {
    SharedPreferences.setMockInitialValues({'app_language': 'en'});
    final prefs = await PreferencesService.init();
    final storage = _MemStorage();
    final client = ApiClient(secureStorage: storage, preferencesService: prefs);

    final fakeRepo = _StubCreatorRepository(client, {
      'id': 'c1',
      'displayName': 'Abebe Studio',
      'status': 'APPROVED',
      'paymentPref': 'TELEBIRR',
      'paymentPhone': '0911223344',
      'telebirrAccountName': 'Abebe Telebirr',
      'paymentAccount': '1000123456789',
      'cbeAccountName': 'Tigist CBE',
      'stats': {
        'totalVideos': 0,
        'publishedVideos': 0,
        'pendingReviewVideos': 0,
        'totalViews': 0,
        'totalLikes': 0,
        'totalWatchMinutes': 0,
        'audienceDemographics': {
          'ageBands': {
            'TODDLER': 0,
            'PRESCHOOL': 0,
            'SCHOOL_AGE': 0,
            'PRE_TEEN': 0,
          },
          'languages': {'am': 0, 'om': 0, 'ti': 0, 'en': 0},
        },
      },
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesServiceProvider.overrideWithValue(prefs),
          secureStorageProvider.overrideWithValue(storage),
          creatorRepositoryProvider.overrideWithValue(fakeRepo),
        ],
        child: const MaterialApp(
          home: CreatorStudioScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('studio_appbar_stats_btn')));
    await tester.pumpAndSettle();

    final demographicsCard = find.byKey(const ValueKey('audience_demographics_card'));
    await tester.ensureVisible(demographicsCard);
    await tester.pumpAndSettle();

    expect(
      find.textContaining('no_audience_data_yet'),
      findsNothing,
    );
    expect(
      find.descendant(of: demographicsCard, matching: find.text('0 Views')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: demographicsCard, matching: find.text('0%')),
      findsNWidgets(4),
    );
    expect(
      find.descendant(of: demographicsCard, matching: find.text('Language')),
      findsNothing,
    );

    final pipelineCard = find.byKey(const ValueKey('content_pipeline_card'));
    await tester.ensureVisible(pipelineCard);
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: pipelineCard, matching: find.text('0 Videos')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: pipelineCard, matching: find.text('0%')),
      findsNWidgets(3),
    );
  });
}
