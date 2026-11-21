import 'package:flutter/material.dart';

/// Approved typography: Inter for primary Latin headings/UI, Niramit for
/// localised text, Hind Siliguri for Bangla glyph coverage.
abstract final class EdoraTypography {
  static const latinFamily = 'Inter';
  static const localFamily = 'Niramit';
  static const banglaFamily = 'HindSiliguri';

  static const List<String> fallback = <String>[banglaFamily, localFamily];

  static TextTheme textTheme({required bool bangla}) {
    final family = bangla ? banglaFamily : latinFamily;
    return TextTheme(
      displayLarge: _style(family, 44, FontWeight.w700, height: 1.12),
      displayMedium: _style(family, 36, FontWeight.w700, height: 1.15),
      displaySmall: _style(family, 30, FontWeight.w700, height: 1.18),
      headlineLarge: _style(family, 28, FontWeight.w700, height: 1.2),
      headlineMedium: _style(family, 24, FontWeight.w700, height: 1.22),
      headlineSmall: _style(family, 20, FontWeight.w700, height: 1.25),
      titleLarge: _style(family, 18, FontWeight.w600, height: 1.3),
      titleMedium: _style(family, 16, FontWeight.w600, height: 1.3),
      titleSmall: _style(family, 14, FontWeight.w600, height: 1.35),
      bodyLarge: _style(family, 15, FontWeight.w400, height: 1.5),
      bodyMedium: _style(family, 14, FontWeight.w400, height: 1.5),
      bodySmall: _style(family, 12.5, FontWeight.w400, height: 1.45),
      labelLarge: _style(family, 14, FontWeight.w600, height: 1.2),
      labelMedium: _style(family, 12.5, FontWeight.w600, height: 1.2),
      labelSmall: _style(family, 11, FontWeight.w600, height: 1.2, letterSpacing: 0.4),
    );
  }

  static TextStyle _style(
    String family,
    double size,
    FontWeight weight, {
    double? height,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: family,
      fontFamilyFallback: family == banglaFamily ? const <String>[latinFamily] : fallback,
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: letterSpacing,
    );
  }
}
