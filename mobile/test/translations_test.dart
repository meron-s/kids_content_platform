import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:ethio_kids_app/core/localization/translations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('JSON Localization & Amharic Quality', () {
    test('en.json and am.json have matching keys and non-empty values', () {
      final enRaw = File('assets/translations/en.json').readAsStringSync();
      final amRaw = File('assets/translations/am.json').readAsStringSync();

      final Map<String, dynamic> enMap = jsonDecode(enRaw);
      final Map<String, dynamic> amMap = jsonDecode(amRaw);

      final missingInAm = enMap.keys.where((k) => !amMap.containsKey(k)).toList();
      final missingInEn = amMap.keys.where((k) => !enMap.containsKey(k)).toList();

      expect(missingInAm, isEmpty, reason: 'Keys missing in am.json: $missingInAm');
      expect(missingInEn, isEmpty, reason: 'Keys missing in en.json: $missingInEn');

      for (final entry in enMap.entries) {
        expect(entry.value.toString().trim(), isNotEmpty, reason: 'Empty en value for ${entry.key}');
      }
      for (final entry in amMap.entries) {
        expect(entry.value.toString().trim(), isNotEmpty, reason: 'Empty am value for ${entry.key}');
      }
    });

    test('translations.dart uses JSON assets without hardcoded translation map', () {
      final dartSource = File('lib/core/localization/translations.dart').readAsStringSync();
      expect(dartSource.contains('_localizedValues'), isFalse);
    });

    test('AppStrings loads JSON assets and formats parameters cleanly', () async {
      await AppStrings.initTranslations();
      expect(AppStrings.isInitialized, isTrue);

      final en = AppStrings('en');
      final am = AppStrings('am');

      expect(en.get('app_name'), 'Ethio Kids');
      expect(am.get('app_name'), 'ኢትዮ ኪድስ');
      expect(am.get('switch_account'), isNot('በሌላ አካውንት'));
      expect(am.get('creator_terms_agree'), isNot(contains('የየይዘት')));
      expect(am.get('resumed_from_time', {'time': '01:20'}), 'ከ01:20 ቀጥሏል');
    });

    test('zero emojis or pictographs exist across lib/ and translation JSONs', () {
      final emojiRegex = RegExp(
        r'[\u{1F000}-\u{1FAFF}\u2300-\u27BF\u200D\uFE0F]',
        unicode: true,
      );

      for (final jsonPath in [
        'assets/translations/en.json',
        'assets/translations/am.json',
      ]) {
        final content = File(jsonPath).readAsStringSync();
        expect(
          emojiRegex.hasMatch(content),
          isFalse,
          reason: 'Emoji or pictograph found in $jsonPath',
        );
      }

      final dartFiles = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));

      for (final file in dartFiles) {
        final content = file.readAsStringSync();
        expect(
          emojiRegex.hasMatch(content),
          isFalse,
          reason: 'Emoji or pictograph found in ${file.path}',
        );
      }
    });

    test('zero inline isAmharic translations exist in features/ or core/widgets/', () {
      for (final dirPath in ['lib/features', 'lib/core/widgets']) {
        final dartFiles = Directory(dirPath)
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'));

        for (final file in dartFiles) {
          final content = file.readAsStringSync();
          expect(
            content.contains('isAmharic'),
            isFalse,
            reason: 'Inline isAmharic check found in ${file.path}',
          );
        }
      }
    });

    test('creator registration and verification require National ID only', () {
      final creatorFiles = [
        'lib/features/auth/presentation/screens/register_screen.dart',
        'lib/features/auth/presentation/screens/creator_register_screen.dart',
        'lib/features/creator/presentation/screens/creator_verification_modal.dart',
        'lib/features/creator/data/models/creator_verification_model.dart',
      ];

      for (final path in creatorFiles) {
        final content = File(path).readAsStringSync();
        expect(content.contains('PASSPORT'), isFalse, reason: 'Found PASSPORT in $path');
        expect(content.contains('TIN_CERTIFICATE'), isFalse, reason: 'Found TIN_CERTIFICATE in $path');
        expect(content.contains('BUSINESS_LICENSE'), isFalse, reason: 'Found BUSINESS_LICENSE in $path');
      }
    });
  });
}
