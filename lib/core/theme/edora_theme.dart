import 'package:flutter/material.dart';

import 'edora_colors.dart';
import 'edora_typography.dart';

/// Material 3 themes carrying the approved EDORA design system.
abstract final class EdoraTheme {
  static ThemeData light({bool bangla = false}) => _build(Brightness.light, bangla);

  static ThemeData dark({bool bangla = false}) => _build(Brightness.dark, bangla);

  static ThemeData _build(Brightness brightness, bool bangla) {
    final isDark = brightness == Brightness.dark;
    final tokens = isDark ? EdoraTokens.dark : EdoraTokens.light;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: EdoraColors.primary,
      onPrimary: Colors.white,
      primaryContainer: isDark ? EdoraColors.sidebarHover : const Color(0xFFE7ECF7),
      onPrimaryContainer: isDark ? Colors.white : EdoraColors.primary,
      secondary: EdoraColors.secondary,
      onSecondary: const Color(0xFF00201C),
      secondaryContainer: isDark ? const Color(0xFF143F3B) : const Color(0xFFD7F5F1),
      onSecondaryContainer: isDark ? const Color(0xFFA7F3EA) : const Color(0xFF0C4A46),
      tertiary: EdoraColors.accent,
      onTertiary: Colors.white,
      error: isDark ? const Color(0xFFF87171) : EdoraColors.error,
      onError: Colors.white,
      errorContainer: isDark ? const Color(0xFF4C1D1D) : const Color(0xFFFEE2E2),
      onErrorContainer: isDark ? const Color(0xFFFECACA) : const Color(0xFF7F1D1D),
      surface: tokens.surface,
      onSurface: tokens.headingText,
      surfaceContainerHighest: tokens.surfaceAlt,
      onSurfaceVariant: tokens.mutedText,
      outline: tokens.border,
      outlineVariant: tokens.border,
      shadow: Colors.black26,
      scrim: Colors.black54,
      inverseSurface: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A),
      onInverseSurface: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      inversePrimary: EdoraColors.secondary,
    );

    final textTheme = EdoraTypography.textTheme(bangla: bangla).apply(
      bodyColor: tokens.headingText,
      displayColor: tokens.headingText,
    );

    OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: isDark ? EdoraColors.darkSurface : EdoraColors.lightBg,
      canvasColor: tokens.surface,
      textTheme: textTheme,
      fontFamily: bangla ? EdoraTypography.banglaFamily : EdoraTypography.latinFamily,
      extensions: <ThemeExtension<dynamic>>[tokens],
      visualDensity: VisualDensity.standard,
      splashFactory: InkSparkle.splashFactory,
      dividerTheme: DividerThemeData(color: tokens.border, thickness: 1, space: 1),
      iconTheme: IconThemeData(color: tokens.mutedText, size: 20),
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.surface,
        foregroundColor: tokens.headingText,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(color: tokens.headingText),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? EdoraColors.darkSurface : Colors.white,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        hintStyle: textTheme.bodyMedium?.copyWith(color: tokens.mutedText),
        labelStyle: textTheme.bodyMedium?.copyWith(color: tokens.mutedText),
        floatingLabelStyle: textTheme.bodySmall?.copyWith(color: EdoraColors.secondary),
        border: border(tokens.border),
        enabledBorder: border(tokens.border),
        focusedBorder: border(EdoraColors.secondary, 1.6),
        errorBorder: border(scheme.error),
        focusedErrorBorder: border(scheme.error, 1.6),
        errorStyle: textTheme.bodySmall?.copyWith(color: scheme.error),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: EdoraColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          disabledBackgroundColor: tokens.border,
          disabledForegroundColor: tokens.mutedText,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: EdoraColors.secondary,
          foregroundColor: const Color(0xFF00201C),
          elevation: 0,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.headingText,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: textTheme.labelLarge,
          side: BorderSide(color: tokens.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: isDark ? EdoraColors.secondary : EdoraColors.primary,
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        // The brand navy can't be read on the dark surface.
        labelColor: isDark ? EdoraColors.secondary : EdoraColors.primary,
        unselectedLabelColor: tokens.mutedText,
        indicatorColor: EdoraColors.secondary,
        dividerColor: tokens.border,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: tokens.surfaceAlt,
        side: BorderSide(color: tokens.border),
        labelStyle: textTheme.labelSmall,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? tokens.surfaceAlt : EdoraColors.primary,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        insetPadding: const EdgeInsets.all(16),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titleTextStyle: textTheme.titleLarge?.copyWith(color: tokens.headingText),
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: tokens.mutedText),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: tokens.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: tokens.border),
        ),
        textStyle: textTheme.bodyMedium,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: tokens.mutedText,
        textColor: tokens.headingText,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: tokens.surface,
        indicatorColor: EdoraColors.secondary.withValues(alpha: 0.18),
        surfaceTintColor: Colors.transparent,
        height: 66,
        labelTextStyle: WidgetStatePropertyAll<TextStyle?>(textTheme.labelSmall),
        iconTheme: const WidgetStatePropertyAll<IconThemeData>(
          IconThemeData(size: 22),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: EdoraColors.secondary,
        linearTrackColor: Color(0x2214B8A6),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: isDark ? tokens.surfaceAlt : EdoraColors.primary,
          borderRadius: BorderRadius.circular(6),
        ),
        textStyle: textTheme.bodySmall?.copyWith(color: Colors.white),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll<Color>(tokens.mutedText.withValues(alpha: 0.4)),
        radius: const Radius.circular(8),
        thickness: const WidgetStatePropertyAll<double>(7),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll<Color>(tokens.tableHeader),
        headingTextStyle: textTheme.labelMedium?.copyWith(color: tokens.mutedText),
        dataTextStyle: textTheme.bodyMedium,
        dividerThickness: 0.6,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: EdoraColors.secondary,
        foregroundColor: Color(0xFF00201C),
      ),
    );
  }
}
