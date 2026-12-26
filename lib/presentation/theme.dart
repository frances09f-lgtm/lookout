import 'package:flutter/material.dart';

import 'expressive.dart';
import 'press_feedback.dart';

/// Lookout's crisp modern Material 3 theme: cool porcelain canvas in light mode,
/// midnight slate in dark mode, hairline-bordered cards, emerald signal CTA,
/// and refined rounded geometry.
class LookoutTheme {
  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: XColors.mintDeep,
      onPrimary: Colors.white,
      secondary: XColors.lavenderDeep,
      onSecondary: Colors.white,
      error: Color(0xFFDC2626),
      onError: Colors.white,
      surface: XColors.bg,
      onSurface: XColors.ink,
      surfaceContainerHighest: XColors.lightTrack,
      onSurfaceVariant: XColors.inkSoft,
      outline: Color(0xFF94A3B8),
      outlineVariant: XColors.lightBorder,
      primaryContainer: XColors.mint,
      onPrimaryContainer: XColors.mintDeep,
      secondaryContainer: XColors.lavender,
      onSecondaryContainer: XColors.lavenderDeep,
      tertiaryContainer: XColors.peach,
      onTertiaryContainer: XColors.peachDeep,
      errorContainer: Color(0xFFFEE2E2),
      onErrorContainer: Color(0xFF991B1B),
    );
    return _build(scheme, dark: false);
  }

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: Color(0xFF34D399),
      onPrimary: Color(0xFF06281C),
      secondary: Color(0xFF818CF8),
      onSecondary: Color(0xFF0F172A),
      error: Color(0xFFF87171),
      onError: Color(0xFF450A0A),
      surface: XColors.darkBg,
      onSurface: XColors.darkInk,
      surfaceContainerHighest: XColors.darkPanelAlt,
      onSurfaceVariant: XColors.darkInkSoft,
      outline: Color(0xFF475569),
      outlineVariant: XColors.darkBorder,
      primaryContainer: Color(0xFF112922),
      onPrimaryContainer: Color(0xFF6EE7B7),
      secondaryContainer: Color(0xFF1E1F3A),
      onSecondaryContainer: Color(0xFFC7D2FE),
      tertiaryContainer: Color(0xFF2B2112),
      onTertiaryContainer: Color(0xFFFCD34D),
      errorContainer: Color(0xFF3B1219),
      onErrorContainer: Color(0xFFFCA5A5),
    );
    return _build(scheme, dark: true);
  }

  static ThemeData _build(ColorScheme scheme, {required bool dark}) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: 'Roboto',
    );
    final panelColor = dark ? XColors.darkPanel : XColors.white;
    final borderColor = dark ? XColors.darkBorder : XColors.lightBorder;
    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        iconTheme: IconThemeData(color: scheme.onSurface),
        titleTextStyle: base.textTheme.titleLarge?.copyWith(
          color: scheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: panelColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      dialogTheme: DialogThemeData(
        elevation: 0,
        backgroundColor: panelColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: borderColor),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: panelColor,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: dark ? XColors.mintDeep : XColors.ink,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontWeight: FontWeight.w700,
            fontSize: 14,
            letterSpacing: -0.1,
          ),
        ).copyWith(backgroundBuilder: LookoutPressFeedback.buttonLayer),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(scheme.onSurface),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          backgroundBuilder: LookoutPressFeedback.buttonLayer,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          backgroundColor: panelColor,
          side: BorderSide(color: borderColor),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ).copyWith(backgroundBuilder: LookoutPressFeedback.buttonLayer),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(backgroundBuilder: LookoutPressFeedback.buttonLayer),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(backgroundBuilder: LookoutPressFeedback.buttonLayer),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        side: BorderSide(color: borderColor),
        backgroundColor: panelColor,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: 2,
        backgroundColor: XColors.mintDeep,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? XColors.darkPanelAlt : XColors.ink,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: DividerThemeData(
        color: borderColor,
        space: 1,
        thickness: 1,
      ),
    );
  }
}
