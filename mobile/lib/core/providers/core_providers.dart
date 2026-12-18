import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../network/api_client.dart';
import '../router/app_router.dart';
import '../storage/preferences_service.dart';
import '../storage/secure_storage_service.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../features/creator/data/creator_repository.dart';
import '../../features/parent/data/parent_repository.dart';
import '../../features/shop/data/shop_repository.dart';
import '../../features/subscription/data/subscription_repository.dart';
import '../../features/video/data/video_repository.dart';

// Storage Providers
final secureStorageProvider = Provider<SecureStorageService>((ref) {
  return SecureStorageService();
});

final preferencesServiceProvider = Provider<PreferencesService>((ref) {
  throw UnimplementedError('preferencesServiceProvider must be overridden in main()');
});

// Network API Client Provider
final apiClientProvider = Provider<ApiClient>((ref) {
  final secureStorage = ref.watch(secureStorageProvider);
  final prefs = ref.watch(preferencesServiceProvider);
  return ApiClient(
    secureStorage: secureStorage,
    preferencesService: prefs,
    onUnauthorized: () {
      ref.read(authProvider.notifier).handleSessionExpired();
      final navContext = rootNavigatorKey.currentContext;
      if (navContext != null && navContext.mounted) {
        navContext.go('/login');
      }
    },
  );
});

// Repositories
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  final storage = ref.watch(secureStorageProvider);
  return AuthRepository(client, storage);
});

final parentRepositoryProvider = Provider<ParentRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return ParentRepository(client);
});

final videoRepositoryProvider = Provider<VideoRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return VideoRepository(client);
});

final creatorRepositoryProvider = Provider<CreatorRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return CreatorRepository(client);
});

final subscriptionRepositoryProvider = Provider<SubscriptionRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return SubscriptionRepository(client);
});

final shopRepositoryProvider = Provider<ShopRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return ShopRepository(client);
});
