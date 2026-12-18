import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_constants.dart';

class PreferencesService {
  final SharedPreferences _prefs;

  PreferencesService(this._prefs);

  static Future<PreferencesService> init() async {
    final prefs = await SharedPreferences.getInstance();
    return PreferencesService(prefs);
  }

  // Active Child Profile Context
  Future<void> setActiveChild({
    required String id,
    required String nickname,
    required String ageBand,
  }) async {
    await _prefs.setString(AppConstants.keyActiveChildId, id);
    await _prefs.setString(AppConstants.keyActiveChildName, nickname);
    await _prefs.setString(AppConstants.keyActiveChildAgeBand, ageBand);
  }

  String? get activeChildId => _prefs.getString(AppConstants.keyActiveChildId);
  String? get activeChildName => _prefs.getString(AppConstants.keyActiveChildName);
  String? get activeChildAgeBand => _prefs.getString(AppConstants.keyActiveChildAgeBand);

  Future<void> clearActiveChild() async {
    await _prefs.remove(AppConstants.keyActiveChildId);
    await _prefs.remove(AppConstants.keyActiveChildName);
    await _prefs.remove(AppConstants.keyActiveChildAgeBand);
  }

  // Language preference
  String get language => _prefs.getString(AppConstants.keyAppLanguage) ?? 'am';
  Future<void> setLanguage(String lang) async {
    await _prefs.setString(AppConstants.keyAppLanguage, lang);
  }

  // Theme mode preference ('light', 'dark', 'system')
  String get themeMode => _prefs.getString('app_theme_mode') ?? 'light';
  Future<void> setThemeMode(String mode) async {
    await _prefs.setString('app_theme_mode', mode);
  }

  // Offline Subscription Cache (User-Isolated)
  static const String _keyCachedSubUserId = 'cached_sub_user_id';
  static const String _keyCachedSubIsActive = 'cached_sub_is_active';
  static const String _keyCachedSubPlanName = 'cached_sub_plan_name';
  static const String _keyCachedSubDaysRemaining = 'cached_sub_days_remaining';

  Future<void> setCachedSubscription({
    required String userId,
    required bool isActive,
    required String planName,
    required int daysRemaining,
  }) async {
    await _prefs.setString(_keyCachedSubUserId, userId);
    await _prefs.setBool(_keyCachedSubIsActive, isActive);
    await _prefs.setString(_keyCachedSubPlanName, planName);
    await _prefs.setInt(_keyCachedSubDaysRemaining, daysRemaining);
  }

  Map<String, dynamic>? getCachedSubscription(String currentUserId) {
    final cachedUserId = _prefs.getString(_keyCachedSubUserId);
    if (cachedUserId == null || cachedUserId != currentUserId) return null;
    if (!_prefs.containsKey(_keyCachedSubIsActive)) return null;
    return {
      'isActive': _prefs.getBool(_keyCachedSubIsActive) ?? false,
      'planName': _prefs.getString(_keyCachedSubPlanName) ?? 'Monthly Pass',
      'daysRemaining': _prefs.getInt(_keyCachedSubDaysRemaining) ?? 0,
    };
  }

  Map<String, dynamic>? get cachedSubscription {
    if (!_prefs.containsKey(_keyCachedSubIsActive)) return null;
    return {
      'isActive': _prefs.getBool(_keyCachedSubIsActive) ?? false,
      'planName': _prefs.getString(_keyCachedSubPlanName) ?? 'Monthly Pass',
      'daysRemaining': _prefs.getInt(_keyCachedSubDaysRemaining) ?? 0,
    };
  }

  Future<void> clearCachedSubscription() async {
    await _prefs.remove(_keyCachedSubUserId);
    await _prefs.remove(_keyCachedSubIsActive);
    await _prefs.remove(_keyCachedSubPlanName);
    await _prefs.remove(_keyCachedSubDaysRemaining);
  }

  // Wipes all local user data across account transitions
  Future<void> clearUserSessionData() async {
    await clearActiveChild();
    await clearCachedSubscription();
    await _prefs.remove('cached_categories_json');
  }

  // Offline Categories & Content Cache
  Future<void> setCachedCategoriesJson(String jsonStr) async {
    await _prefs.setString('cached_categories_json', jsonStr);
  }

  String? get cachedCategoriesJson => _prefs.getString('cached_categories_json');
}
