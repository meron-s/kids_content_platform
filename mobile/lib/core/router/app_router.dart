import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../constants/api_endpoints.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../features/parent/presentation/providers/parent_provider.dart';
import '../../features/subscription/presentation/providers/subscription_provider.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/creator/presentation/screens/creator_studio_screen.dart';
import '../../features/creator/presentation/screens/creator_stats_screen.dart';
import '../../features/creator/presentation/screens/creator_channel_screen.dart';
import '../../features/home/presentation/screens/child_select_screen.dart';
import '../../features/home/presentation/screens/kids_home_screen.dart';
import '../../features/home/presentation/screens/splash_screen.dart';
import '../../features/home/presentation/screens/app_loading_screen.dart';
import '../../features/parent/presentation/screens/child_lockout_screen.dart';
import '../../features/parent/presentation/screens/parent_dashboard_screen.dart';
import '../../features/search/presentation/screens/search_screen.dart';
import '../../features/shorts/presentation/screens/shorts_screen.dart';
import '../../features/subscription/presentation/screens/subscription_screen.dart';
import '../../features/video/presentation/screens/video_player_screen.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

class RouterNotifier extends ChangeNotifier {
  final Ref _ref;

  RouterNotifier(this._ref) {
    _ref.listen<AuthState>(
      authProvider,
      (previous, next) => notifyListeners(),
    );
    _ref.listen<SubscriptionState>(
      subscriptionProvider,
      (previous, next) => notifyListeners(),
    );
  }
}

final routerNotifierProvider = Provider<RouterNotifier>((ref) {
  return RouterNotifier(ref);
});

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = ref.watch(routerNotifierProvider);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    refreshListenable: notifier,
    initialLocation: '/splash',
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final isAuth = authState.isAuthenticated;
      final loc = state.matchedLocation;
      final isSplash = loc == '/splash' || loc == '/loading';
      final isLoggingIn =
          loc == '/login' || loc == '/register' || loc == '/register-creator';
      final role = (authState.user?.role ?? '').toUpperCase();
      final isBlockedAdmin =
          role == 'ADMIN' || role == 'SUPER_ADMIN' || role == 'MODERATOR';
      final isCreator = role == 'CREATOR';

      // Always permit splash screen and full-screen loading screen to render and execute its animation & checks
      if (isSplash) {
        return null;
      }

      if (isBlockedAdmin) {
        return loc == '/login' ? null : '/login';
      }

      if (!isAuth && !isLoggingIn) {
        return '/login';
      }

      if (isAuth) {
        if (isCreator) {
          // Creator only accesses Creator Studio, never child selection or kids feed
          if (isLoggingIn ||
              loc == '/select-child' ||
              loc == '/kids-home' ||
              loc == '/parent-dashboard' ||
              loc == '/subscription-pay') {
            return '/creator-studio';
          }
        } else {
          // Parents and kids cannot access Creator Studio
          if (loc == '/creator-studio' || loc == '/creator-stats') {
            return '/kids-home';
          }

          final subState = ref.read(subscriptionProvider);
          final hasSub = subState.hasActiveSubscription;
          final isPaying = loc == '/subscription-pay';

          // Only show the full-screen loader on the very first subscription
          // fetch. Background refreshes (e.g. opening the subscription modal)
          // must not navigate the user away from the current screen.
          if (!subState.isInitialized) {
            if (!isLoggingIn && !isPaying) {
              return '/loading';
            }
            return null;
          }

          // Strict Paywall Gate: unsubscribed parents must go to subscription payment
          if (!hasSub) {
            return isPaying ? null : '/subscription-pay';
          }

          if (isPaying || isLoggingIn) {
            final children = ref.read(parentProvider).children;
            return children.length > 1 ? '/select-child' : '/kids-home';
          }
        }
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/loading',
        builder: (context, state) => const AppLoadingScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) {
          final roleParam = state.uri.queryParameters['role'];
          final extraRole = state.extra is int ? state.extra as int : null;
          final initialRole = extraRole ?? (roleParam == 'creator' ? 1 : 0);
          return RegisterScreen(initialRoleIndex: initialRole);
        },
      ),
      GoRoute(
        path: '/register-creator',
        builder: (context, state) => const RegisterScreen(initialRoleIndex: 1),
      ),
      GoRoute(
        path: '/select-child',
        builder: (context, state) => const ChildSelectScreen(),
      ),
      GoRoute(
        path: '/kids-home',
        builder: (context, state) {
          final tabParam = state.uri.queryParameters['tab'];
          final initialTab = tabParam == 'favorites' ? 2 : 0;
          return KidsHomeScreen(initialTabIndex: initialTab);
        },
      ),
      GoRoute(
        path: '/child-lockout',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return ChildLockoutScreen(
            lockoutReason: extra['reason'] as String? ?? 'DAILY_LIMIT_EXCEEDED',
            childNickname: extra['nickname'] as String?,
            dailyLimitMin: (extra['dailyLimitMin'] as num?)?.toInt(),
            watchedMin: (extra['watchedMin'] as num?)?.toInt(),
            bedtimeStart: extra['bedtimeStart'] as String?,
            bedtimeEnd: extra['bedtimeEnd'] as String?,
          );
        },
      ),
      GoRoute(
        path: '/parent-dashboard',
        builder: (context, state) => const ParentDashboardScreen(),
      ),
      GoRoute(
        path: '/creator-studio',
        builder: (context, state) => const CreatorStudioScreen(),
      ),
      GoRoute(
        path: '/creator-stats',
        builder: (context, state) => const CreatorStatsScreen(),
      ),
      GoRoute(
        path: '/shorts',
        builder: (context, state) => const ShortsScreen(),
      ),
      GoRoute(
        path: '/search',
        builder: (context, state) => const SearchScreen(),
      ),
      GoRoute(
        path: '/subscription-pay',
        builder: (context, state) => const SubscriptionScreen(),
      ),
      GoRoute(
        path: '/creator-channel/:id',
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return CreatorChannelScreen(creatorId: id);
        },
      ),
      GoRoute(
        path: '/video-player',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          final videoId = extra['id'] as String? ?? extra['videoId'] as String?;
          final creatorId = extra['creatorId'] as String? ??
              (extra['creator'] is Map ? (extra['creator'] as Map)['id'] as String? : null) ??
              extra['channelId'] as String?;
          final protocol = ApiEndpoints.activeHost.contains('127.0.0.1') ||
                  ApiEndpoints.activeHost.contains('localhost') ||
                  ApiEndpoints.activeHost.startsWith('10.')
              ? 'http'
              : 'https';
          final playbackUrl = extra['playbackUrl'] as String? ??
              extra['streamUrl'] as String? ??
              (videoId != null && videoId.isNotEmpty
                  ? '$protocol://${ApiEndpoints.activeHost}/api/v1/videos/$videoId/stream'
                  : '');
          return VideoPlayerScreen(
            videoId: videoId,
            creatorId: creatorId,
            playbackUrl: playbackUrl,
            title: extra['title'] as String? ?? 'Video',
            description: extra['description'] as String?,
            publishedAt: extra['publishedAt'] as String?,
            views: extra['views'] as String?,
            likes: (extra['likes'] as num?)?.toInt(),
            isFavorite: extra['isFavorite'] as bool?,
            channelName: extra['channelName'] as String?,
            channelAvatar: extra['channelAvatar'] as String?,
            ageBand: extra['ageBand'] as String?,
            tags: (extra['tags'] as List<dynamic>?)?.map((e) => e.toString()).toList(),
            isCreator: extra['isCreator'] as bool? ?? false,
            status: extra['status'] as String?,
            videoType: extra['videoType'] as String?,
            language: extra['language'] as String?,
            durationSeconds: (extra['durationSeconds'] as num?)?.toInt() ??
                (extra['durationSec'] as num?)?.toInt(),
            createdAt: extra['createdAt'] as String?,
          );
        },
      ),
    ],
  );
});
