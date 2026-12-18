import 'package:flutter/material.dart';

class AppColors {
  // Vibrant Cartoon Sky-Blue Palette from Mascot Logo Background (#5ACBFD / #60CBFF)
  static const Color primary = Color(0xFF63C7F2);        // Clear sky blue
  static const Color primaryDark = Color(0xFF2479B5);    // Deep blue for contrast
  static const Color primaryLight = Color(0xFFE7F7FC);   // Soft sky wash
  static const Color primaryDarkContainer = Color(0xFF142A3A);
  static const Color primaryDarkBorder = Color(0xFF25485E);
  static const Color secondary = Color(0xFF32C5B5);      // Fresh aqua
  static const Color accent = Color(0xFFFF6B61);         // Friendly coral

  // Neutrals (Soft Clean Sky-Tinted Palette)
  static const Color background = Color(0xFFF7FAFC);     // Cool, airy canvas
  static const Color surface = Color(0xFFFFFFFF);        // Crisp white card
  static const Color surfaceSubtle = Color(0xFFF0F7FA);  // Subtle tinted container
  static const Color textPrimary = Color(0xFF142238);    // Deep navy ink
  static const Color textSecondary = Color(0xFF708197);  // Muted slate
  static const Color border = Color(0xFFDCEAF1);         // Soft blue-grey border

  // Highlights & Badges
  static const Color starGold = Color(0xFFFFB84A);       // Rating star
  static const Color chipInactive = Color(0xFFFFFFFF);   // Inactive Pill White
  static const Color chipInactiveBorder = Color(0xFFDCEAF4);

  // Age band color coding
  static const Color toddler = Color(0xFFFFD166);        // Sunbeam Yellow (1-3)
  static const Color preschool = Color(0xFF5ACBFD);      // Sky Blue (4-6)
  static const Color schoolAge = Color(0xFF2EC4B6);      // Aqua Marine (7-9)
  static const Color preTeen = Color(0xFF8338EC);        // Storybook Violet (10-12)

  static Color getAgeBandColor(String band) {
    switch (band.toUpperCase()) {
      case 'TODDLER':
        return toddler;
      case 'PRESCHOOL':
        return preschool;
      case 'SCHOOL_AGE':
        return schoolAge;
      case 'PRE_TEEN':
        return preTeen;
      default:
        return primary;
    }
  }
}
