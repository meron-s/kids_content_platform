class AppConstants {
  static const String appName = 'Ethio Kids';
  static const String appTagline = 'Safe, Joyful & Educational Ethiopian Stories';

  // Secure Storage Keys
  static const String keyAccessToken = 'ethio_kids_access_token';
  static const String keyRefreshToken = 'ethio_kids_refresh_token';
  static const String keyUserRole = 'ethio_kids_user_role';
  static const String keyCachedUserJson = 'ethio_kids_cached_user_json';

  // Shared Preferences Keys
  static const String keyActiveChildId = 'active_child_profile_id';
  static const String keyActiveChildName = 'active_child_name';
  static const String keyActiveChildAgeBand = 'active_child_age_band';
  static const String keyAppLanguage = 'app_language';

  // Age Bands
  static const List<String> ageBands = [
    'TODDLER',     // 1-3
    'PRESCHOOL',   // 4-6
    'SCHOOL_AGE',  // 7-9
    'PRE_TEEN'     // 10-12
  ];

  // Supported Ethiopian Languages
  static const Map<String, String> supportedLanguages = {
    'am': 'አማርኛ (Amharic)',
    'en': 'English',
    'om': 'Afaan Oromoo',
    'ti': 'ትግርኛ (Tigrinya)',
  };
}
