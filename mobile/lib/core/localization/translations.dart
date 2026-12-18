import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app_language_provider.dart';

class AppStrings {
  final String language;

  AppStrings(this.language);

  bool get isAmharic => language == 'am';

  // Loaded JSON translations
  static Map<String, String> _engJson = {};
  static Map<String, String> _amharicJson = {};
  static bool _isInitialized = false;
  static bool get isInitialized => _isInitialized;

  /// Loads `en.json` and `am.json` from assets at app startup.
  static Future<void> initTranslations() async {
    try {
      final engString = await rootBundle.loadString('assets/translations/en.json');
      final amharicString = await rootBundle.loadString('assets/translations/am.json');
      loadFromJsonStrings(engString, amharicString);
      if (kDebugMode) {
        debugPrint(
          'Loaded ${_engJson.length} English and ${_amharicJson.length} Amharic translation keys from JSON assets.',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error loading JSON translations from assets: $e');
      }
    }
  }

  /// Populates translation maps directly from JSON strings (useful in startup and tests).
  static void loadFromJsonStrings(String enJson, String amJson) {
    final Map<String, dynamic> engMap = json.decode(enJson);
    _engJson = engMap.map((key, value) => MapEntry(key, value.toString()));

    final Map<String, dynamic> amharicMap = json.decode(amJson);
    _amharicJson = amharicMap.map((key, value) => MapEntry(key, value.toString()));
    _isInitialized = true;
  }

  String get(String key, [Map<String, String>? params]) {
    String? text;
    if (language == 'en') {
      text = _engJson[key];
    } else {
      text = _amharicJson[key];
    }

    text ??= _engJson[key] ?? _amharicJson[key] ?? key;

    if (params != null) {
      params.forEach((k, v) {
        text = text!.replaceAll('{$k}', v);
      });
    }
    return text!.replaceAll('\\n', '\n').replaceAll('/n', '\n');
  }

  String call(String key, [Map<String, String>? params]) => get(key, params);

  String getAgeBandDisplay(String ageBand) {
    switch (ageBand.toUpperCase()) {
      case 'TODDLER':
        return '${get('toddler')} (${get('toddler_range')})';
      case 'PRESCHOOL':
        return '${get('preschool')} (${get('preschool_range')})';
      case 'SCHOOL_AGE':
        return '${get('school_age')} (${get('school_age_range')})';
      case 'PRE_TEEN':
        return '${get('pre_teen')} (${get('pre_teen_range')})';
      default:
        return ageBand;
    }
  }

  String getAgeBandRange(String ageBand) {
    switch (ageBand.toUpperCase()) {
      case 'TODDLER':
        return get('toddler_range');
      case 'PRESCHOOL':
        return get('preschool_range');
      case 'SCHOOL_AGE':
        return get('school_age_range');
      case 'PRE_TEEN':
        return get('pre_teen_range');
      default:
        return '';
    }
  }

  String getAgeBandDesc(String ageBand) {
    switch (ageBand.toUpperCase()) {
      case 'TODDLER':
        return get('toddler_desc');
      case 'PRESCHOOL':
        return get('preschool_desc');
      case 'SCHOOL_AGE':
        return get('school_age_desc');
      case 'PRE_TEEN':
        return get('pre_teen_desc');
      default:
        return '';
    }
  }

  String getAgeBandCompact(String ageBand) {
    switch (ageBand.toUpperCase()) {
      case 'TODDLER':
        return get('age_band_badge_toddler');
      case 'PRESCHOOL':
        return get('age_band_badge_preschool');
      case 'SCHOOL_AGE':
        return get('age_band_badge_school_age');
      case 'PRE_TEEN':
        return get('age_band_badge_pre_teen');
      default:
        return ageBand;
    }
  }

  String translatePlanName(String? planName) {
    if (planName == null || planName.trim().isEmpty) {
      return get('family_pass');
    }
    final lower = planName.toLowerCase().trim();
    if (lower.contains('quarter') || lower.contains('3 ወር') || lower.contains('የ3 ወር')) {
      return get('plan_quarterly');
    }
    if (lower.contains('annual') || lower.contains('year') || lower.contains('ዓመታዊ')) {
      return get('plan_annual');
    }
    if (lower.contains('month') || lower.contains('ወር') || lower.contains('ወርሃዊ')) {
      return get('plan_monthly');
    }
    if (lower.contains('family') || lower.contains('pass') || lower.contains('ፓስ') || lower.contains('ምዝገባ')) {
      return get('family_pass');
    }
    return planName;
  }
}

final appStringsProvider = Provider<AppStrings>((ref) {
  final lang = ref.watch(appLanguageProvider);
  return AppStrings(lang);
});
