import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../storage/preferences_service.dart';
import '../providers/core_providers.dart';

class AppLanguageNotifier extends StateNotifier<String> {
  final PreferencesService _prefs;

  AppLanguageNotifier(this._prefs) : super(_prefs.language);

  Future<void> setLanguage(String lang) async {
    if (state == lang) return;
    await _prefs.setLanguage(lang);
    state = lang;
  }

  Future<void> toggleLanguage() async {
    final newLang = state == 'am' ? 'en' : 'am';
    await setLanguage(newLang);
  }
}

final appLanguageProvider = StateNotifierProvider<AppLanguageNotifier, String>((ref) {
  final prefs = ref.watch(preferencesServiceProvider);
  return AppLanguageNotifier(prefs);
});
