class ApiEndpoints {
  // Configured active host for the backend API (Production Vercel deployment)
  static String activeHost = 'ethio-kids.vercel.app';

  // Candidate hosts tried automatically in fallback order:
  static const List<String> candidateHosts = [
    'ethio-kids.vercel.app',
  ];

  static String get baseUrl {
    final protocol = activeHost.contains('127.0.0.1') ||
            activeHost.contains('localhost') ||
            activeHost.startsWith('10.')
        ? 'http'
        : 'https';
    return '$protocol://$activeHost/api/v1';
  }

  static void setActiveHost(String host) {
    activeHost = host
        .replaceAll('http://', '')
        .replaceAll('https://', '')
        .replaceAll('/api/v1', '')
        .replaceAll('/', '')
        .trim();
  }

  static String resolveUrl(String? url) {
    if (url == null || url.isEmpty) return '';
    final protocol = activeHost.contains('127.0.0.1') ||
            activeHost.contains('localhost') ||
            activeHost.startsWith('10.')
        ? 'http'
        : 'https';
    if (url.startsWith('/')) {
      return '$protocol://$activeHost$url';
    }
    // Route any MinIO /ethio-kids-media asset through the backend proxy on port 4000
    if (url.contains('/ethio-kids-media/')) {
      final mediaPath = url.substring(url.indexOf('/ethio-kids-media/'));
      return '$protocol://$activeHost$mediaPath';
    }
    return url
        .replaceAll('127.0.0.1:4000', activeHost)
        .replaceAll('localhost:4000', activeHost)
        .replaceAll('127.0.0.1:9000', activeHost)
        .replaceAll('localhost:9000', activeHost);
  }

  static String resolveMediaUrl(String? url) => resolveUrl(url);

  // Auth endpoints
  static const String registerParent = '/mobile/auth/register';
  static const String registerCreator = '/mobile/auth/register-creator';
  static const String login = '/mobile/auth/login';
  static const String refresh = '/mobile/auth/refresh';
  static const String me = '/mobile/auth/me';
  static const String verifyPin = '/mobile/auth/verify-pin';
  static const String logout = '/mobile/auth/logout';

  // Parent & Children endpoints
  static const String parentProfile = '/mobile/parent/profile';
  static const String parentAvatar = '/mobile/parent/avatar';
  static const String children = '/mobile/parent/children';
  static const String parentPin = '/mobile/parent/pin';
  static const String parentPinReset = '/mobile/parent/pin/reset';

  // Streaming & Playback
  static const String categories = '/categories';
  static const String publishedVideos = '/videos';
  static const String shortVideos = '/videos/shorts';
  static const String favoriteVideos = '/videos/favorites';
  static const String search = '/videos/search';
  static String videoPlayback(String videoId) => '/videos/$videoId/playback';
  static String videoFavorite(String videoId) => '/videos/$videoId/favorite';
  static String videoProgress(String videoId) => '/videos/$videoId/progress';
  static String videoReport(String videoId) => '/videos/$videoId/report';
  static String childHistory(String childId) => '/mobile/parent/children/$childId/history';

  // Creator Studio endpoints
  static const String creatorProfile = '/creator/profile';
  static const String creatorAvatar = '/creator/avatar';
  static const String creatorBanner = '/creator/banner';
  static String creatorChannel(String id) => '/creator/channel/$id';
  static const String creatorUploadInitiate = '/creator/uploads/initiate';
  static const String creatorThumbnailInitiate = '/creator/uploads/thumbnail-init';
  static const String creatorUploadComplete = '/creator/uploads/complete';
  static const String creatorVideos = '/creator/videos';
  static String creatorVideoById(String id) => '/creator/videos/$id';
  static String creatorVideoSubmit(String id) => '/creator/videos/$id/submit';
  static const String creatorVerification = '/creator/verification';
  static const String creatorVerificationDocuments = '/creator/verification/documents';
  static String creatorVerificationDocument(String id) => '/creator/verification/documents/$id';
  static const String creatorVerificationSubmit = '/creator/verification/submit';
  static const String creatorLedgerBalance = '/creator/ledger/balance';
  static const String creatorLedgerHistory = '/creator/ledger/history';
  static const String creatorPayouts = '/creator/payouts';
  static const String creatorPayoutsRequest = '/creator/payouts/request';

  // Notifications
  static const String notifications = '/notifications';
  static const String notificationsUnreadCount = '/notifications/unread-count';
  static const String notificationsReadAll = '/notifications/read-all';
  static String notificationRead(String id) => '/notifications/$id/read';

  // Subscriptions & Payments
  static const String subscriptionPlans = '/subscriptions/plans';
  static const String paymentAccounts = '/subscriptions/payment-accounts';
  static const String verifyReceipt = '/subscriptions/verify-receipt';
  // static const String subscriptionCheckout = '/subscriptions/checkout'; // Legacy Chapa/Stripe checkout
  static const String subscriptionCheckout = '/subscriptions/checkout';
  static const String mySubscription = '/subscriptions/me';
  static const String cancelSubscription = '/subscriptions/cancel';

  // Content Shop Marketplace
  static const String shopProducts = '/shop/products';
  static String shopProductById(String id) => '/shop/products/$id';
  static const String shopVerifyPin = '/shop/verify-pin';
  static const String shopCheckout = '/shop/checkout';
  static const String shopPurchases = '/shop/purchases';
}
