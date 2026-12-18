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
import 'package:ethio_kids_app/features/auth/data/models/user_model.dart';
import 'package:ethio_kids_app/features/creator/data/creator_repository.dart';
import 'package:ethio_kids_app/features/home/presentation/screens/kids_home_screen.dart';
import 'package:ethio_kids_app/features/parent/data/models/child_profile_model.dart';
import 'package:ethio_kids_app/features/parent/data/parent_repository.dart';
import 'package:ethio_kids_app/features/search/presentation/screens/search_screen.dart';
import 'package:ethio_kids_app/features/shorts/presentation/screens/shorts_screen.dart';
import 'package:ethio_kids_app/features/subscription/data/models/subscription_model.dart';
import 'package:ethio_kids_app/features/subscription/data/subscription_repository.dart';
import 'package:ethio_kids_app/features/video/data/models/playback_model.dart';
import 'package:ethio_kids_app/features/video/data/video_repository.dart';
import 'package:ethio_kids_app/features/video/presentation/screens/video_player_screen.dart';

class _MemStorage extends SecureStorageService {
  _MemStorage() : super(null);
  @override
  Future<String?> getAccessToken() async => 'tok';
  @override
  Future<String?> getRefreshToken() async => 'ref';
  @override
  Future<String?> getUserJson() async => null;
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

class _FakeVideoRepo extends VideoRepository {
  bool favoriteState = false;
  int likesCount = 5;
  int toggleCalls = 0;
  int reportCalls = 0;

  _FakeVideoRepo(super.client);

  @override
  Future<List<Map<String, dynamic>>> getCategories() async => [
        {'id': 'cat-1', 'name': 'Stories'},
        {'id': 'cat-2', 'name': 'Songs'},
      ];

  @override
  Future<List<Map<String, dynamic>>> getPublishedVideos({
    String? category,
    String? ageBand,
    String? search,
    String? videoType = 'LONG_FORM',
  }) async =>
      [
        {
          'id': 'vid-1',
          'title': 'Abebe & The Lion',
          'description':
              'A joyful Ethiopian folktale about friendship and kindness for young children.',
          'creatorId': 'creator-1',
          'channelName': 'Ethio Tales',
          'channelAvatar': '',
          'durationSec': 180,
          'duration': '03:00',
          'views': '12 views',
          'likes': likesCount,
          'isFavorite': favoriteState,
          'thumbnail': '',
          'videoType': 'LONG_FORM',
          'ageBand': 'PRESCHOOL',
          'categoryId': 'cat-1',
          'category': 'Stories',
          'streamUrl': 'https://example.com/v1.mp4',
          'playbackUrl': 'https://example.com/v1.mp4',
          'publishedAt': '2026-11-01T00:00:00Z',
          'tags': ['Folktale'],
        },
        {
          'id': 'vid-2',
          'title': 'Amharic Alphabet Song',
          'description': 'Sing along with Fidel!',
          'creatorId': 'creator-1',
          'channelName': 'Ethio Tales',
          'channelAvatar': '',
          'durationSec': 120,
          'duration': '02:00',
          'views': '45 views',
          'likes': 9,
          'isFavorite': false,
          'thumbnail': '',
          'videoType': 'LONG_FORM',
          'ageBand': 'TODDLER',
          'categoryId': 'cat-2',
          'category': 'Songs',
          'streamUrl': 'https://example.com/v2.mp4',
          'playbackUrl': 'https://example.com/v2.mp4',
          'publishedAt': '2026-11-02T00:00:00Z',
          'tags': ['Songs'],
        },
      ];

  @override
  Future<List<Map<String, dynamic>>> getShortVideos({
    String? ageBand,
    String? language,
  }) async =>
      [
        {
          'id': 'short-uuid-1',
          'title': 'Quick Counting 1-10',
          'description': 'Fun counting short',
          'creatorId': 'creator-1',
          'channelName': 'Ethio Tales',
          'channelAvatar': '',
          'durationSec': 30,
          'duration': '00:30',
          'views': '100 views',
          'likes': likesCount,
          'isFavorite': favoriteState,
          'thumbnail': '',
          'videoType': 'SHORT_FORM',
          'ageBand': 'PRESCHOOL',
          'category': 'Songs',
          'streamUrl': 'https://example.com/s1.mp4',
          'playbackUrl': 'https://example.com/s1.mp4',
          'tags': ['Math'],
        }
      ];

  @override
  Future<List<Map<String, dynamic>>> getFavoriteVideos() async {
    if (!favoriteState) return [];
    final all = await getPublishedVideos();
    return [all.first];
  }

  @override
  Future<Map<String, dynamic>?> getVideoById(String videoId) async => {
        'id': videoId,
        'creatorId': 'creator-1',
        'channelName': 'Ethio Tales',
        'isFavorite': favoriteState,
        'likes': likesCount,
      };

  @override
  Future<PlaybackModel> getPlaybackAuthorization({
    required String videoId,
    required String videoTitle,
  }) async {
    return PlaybackModel(
      videoId: videoId,
      title: videoTitle,
      playbackUrl: 'https://example.com/v1.mp4',
      expiresIn: 7200,
    );
  }

  @override
  Future<int> getWatchProgress(String videoId) async => 0;

  @override
  Future<({bool isFavorite, int totalLikes})> toggleFavorite(String videoId) async {
    toggleCalls++;
    favoriteState = !favoriteState;
    likesCount += favoriteState ? 1 : -1;
    return (isFavorite: favoriteState, totalLikes: likesCount);
  }

  @override
  Future<bool> reportVideo({
    required String videoId,
    required String reason,
    String? details,
  }) async {
    reportCalls++;
    return true;
  }

  @override
  Future<({List<Map<String, dynamic>> channels, List<Map<String, dynamic>> videos})> search({
    required String query,
  }) async {
    return (
      channels: [
        {
          'id': 'creator-1',
          'displayName': 'Ethio Tales',
          'bio': 'Stories for kids',
          'avatarUrl': '',
          'videoCount': 2,
        }
      ],
      videos: await getPublishedVideos(),
    );
  }
}

class _FakeCreatorRepo extends CreatorRepository {
  _FakeCreatorRepo(super.client);
}

class _FakeSubRepo extends SubscriptionRepository {
  _FakeSubRepo(super.client);
  @override
  Future<({List<SubscriptionPlanModel> plans, String detectedCountry, bool isEthiopia})> getPlans() async =>
      (plans: <SubscriptionPlanModel>[], detectedCountry: 'ET', isEthiopia: true);
  @override
  Future<UserSubscriptionModel?> getMySubscription() async => null;
}

class _FakeAuthRepo extends AuthRepository {
  _FakeAuthRepo(super.client, super.storage);
  @override
  Future<UserModel> getMe() async => UserModel(
        id: 'parent-user-1',
        email: '',
        phone: '+251911223344',
        role: 'PARENT',
        status: 'ACTIVE',
        fullName: 'Abebe Bikila',
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  setUpAll(() async {
    await AppStrings.initTranslations();
  });

  Future<(ProviderContainer, _FakeVideoRepo, PreferencesService)> createTestEnv() async {
    SharedPreferences.setMockInitialValues({'app_language': 'en'});
    final prefs = await PreferencesService.init();
    final storage = _MemStorage();
    final client = ApiClient(secureStorage: storage, preferencesService: prefs);
    final videoRepo = _FakeVideoRepo(client);
    final container = ProviderContainer(
      overrides: [
        preferencesServiceProvider.overrideWithValue(prefs),
        secureStorageProvider.overrideWithValue(storage),
        authRepositoryProvider.overrideWithValue(_FakeAuthRepo(client, storage)),
        parentRepositoryProvider.overrideWithValue(_FakeParentRepo(client)),
        videoRepositoryProvider.overrideWithValue(videoRepo),
        creatorRepositoryProvider.overrideWithValue(_FakeCreatorRepo(client)),
        subscriptionRepositoryProvider.overrideWithValue(_FakeSubRepo(client)),
      ],
    );
    return (container, videoRepo, prefs);
  }

  testWidgets('KidsHomeScreen filters categories, navigates to Search, and switches to Favorites',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final (container, videoRepo, _) = await createTestEnv();
    addTearDown(container.dispose);

    final router = GoRouter(
      initialLocation: '/kids-home',
      routes: [
        GoRoute(
          path: '/kids-home',
          builder: (_, _) => const KidsHomeScreen(),
        ),
        GoRoute(
          path: '/search',
          builder: (_, _) => const SearchScreen(),
        ),
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    // First video visible under "All"
    expect(find.text('Abebe & The Lion'), findsOneWidget);

    // Filter by "Songs" category -> shows second video
    await tester.tap(find.text('Songs'));
    await tester.pumpAndSettle();
    expect(find.text('Abebe & The Lion'), findsNothing);
    expect(find.text('Amharic Alphabet Song'), findsOneWidget);

    // Switch back to "All"
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(find.text('Abebe & The Lion'), findsOneWidget);

    // Switch to Favorites tab (empty initially)
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    expect(find.text('No favorites yet'), findsOneWidget);

    // Simulate favoriting and refresh Favorites
    videoRepo.favoriteState = true;
    await tester.tap(find.byIcon(Icons.refresh_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Abebe & The Lion'), findsOneWidget);

    // Navigate to Search
    await tester.tap(find.byIcon(Icons.search_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Popular Topics'), findsOneWidget);
  });

  testWidgets('VideoPlayerScreen like button, mute, description, Up Next, and report work',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final (container, videoRepo, _) = await createTestEnv();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: VideoPlayerScreen(
            videoId: 'vid-1',
            creatorId: 'creator-1',
            playbackUrl: 'https://example.com/v1.mp4',
            title: 'Abebe & The Lion',
            description:
                'A joyful Ethiopian folktale about friendship and kindness for young children. '
                'This story teaches empathy, sharing, and respect for nature across generations.',
            views: '12 views',
            likes: 5,
            isFavorite: false,
            channelName: 'Ethio Tales',
            ageBand: 'PRESCHOOL',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Title, channel, and initial likes visible
    expect(find.text('Abebe & The Lion'), findsOneWidget);
    expect(find.text('Ethio Tales'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);

    // Tap Like button -> increments to 6 and calls toggleFavorite
    await tester.tap(find.byIcon(Icons.favorite_border_rounded));
    await tester.pumpAndSettle();
    expect(videoRepo.toggleCalls, 1);
    expect(find.text('6'), findsOneWidget);
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);

    // Tap Mute button -> changes icon to volume_off_rounded
    await tester.tap(find.byIcon(Icons.volume_up_rounded));
    await tester.pump();
    expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);

    // Description Show more / Show less
    await tester.tap(find.text('Show more'));
    await tester.pump();
    expect(find.text('Show less'), findsOneWidget);

    // Up Next renders sibling video
    expect(find.text('Up Next'), findsOneWidget);
    expect(find.text('Amharic Alphabet Song'), findsOneWidget);

    // Open Report sheet and submit
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    expect(find.text('Report Video'), findsOneWidget);
    await tester.tap(find.text('Submit Report'));
    await tester.pumpAndSettle();
    expect(videoRepo.reportCalls, 1);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('SearchScreen searches and filters channels/videos', (tester) async {
    final (container, _, _) = await createTestEnv();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: SearchScreen(),
        ),
      ),
    );
    await tester.pump();

    // Tap a suggested topic chip
    await tester.tap(find.text('#ተረት'));
    await tester.pumpAndSettle();

    expect(find.text('Ethio Tales'), findsOneWidget);
    expect(find.text('Abebe & The Lion'), findsOneWidget);

    // Filter by Channels only
    await tester.tap(find.text('Channels (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Ethio Tales'), findsOneWidget);
    expect(find.text('Abebe & The Lion'), findsNothing);
  });

  testWidgets('ShortsScreen renders shorts, mute toggle, and like button', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final (container, videoRepo, _) = await createTestEnv();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: ShortsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Quick Counting 1-10'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);

    // Tap like button on short
    await tester.tap(find.byIcon(Icons.favorite_border_rounded));
    await tester.pumpAndSettle();
    expect(videoRepo.toggleCalls, 1);
    expect(find.text('6'), findsOneWidget);

    // Tap mute button on short
    await tester.tap(find.text('Audio'));
    await tester.pump();
    expect(find.text('Mute'), findsOneWidget);
  });
}
