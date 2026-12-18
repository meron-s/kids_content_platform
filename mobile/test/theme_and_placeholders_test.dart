import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ethio_kids_app/core/theme/app_colors.dart';
import 'package:ethio_kids_app/core/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('AppTheme & Typography Verification', () {
    test('LightTheme uses Outfit typography and AppColors', () {
      final theme = AppTheme.lightTheme;
      expect(theme.useMaterial3, isTrue);
      expect(theme.colorScheme.primary, AppColors.primary);
      expect(theme.scaffoldBackgroundColor, AppColors.background);
      expect(theme.textTheme.bodyLarge?.fontFamily, contains('Outfit'));
    });

    test('DarkTheme uses Outfit typography and AppColors', () {
      final theme = AppTheme.darkTheme;
      expect(theme.useMaterial3, isTrue);
      expect(theme.colorScheme.primary, AppColors.primary);
      expect(theme.textTheme.bodyLarge?.fontFamily, contains('Outfit'));
    });
  });

  group('AppColors Palette Verification', () {
    test('Age band colors match specification', () {
      expect(AppColors.getAgeBandColor('TODDLER'), AppColors.toddler);
      expect(AppColors.getAgeBandColor('PRESCHOOL'), AppColors.preschool);
      expect(AppColors.getAgeBandColor('SCHOOL_AGE'), AppColors.schoolAge);
      expect(AppColors.getAgeBandColor('PRE_TEEN'), AppColors.preTeen);
      expect(AppColors.getAgeBandColor('UNKNOWN'), AppColors.primary);
    });
  });
}
