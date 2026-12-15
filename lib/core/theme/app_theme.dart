import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Centralized Material theme builder for Ihkam.
abstract final class AppTheme {
  static const String uiFontFamily = 'IBMPlexSansArabic';

  static ThemeData fromPalette(AppPalette palette) {
    final isDark = palette.isDark;
    final colorScheme = isDark
        ? ColorScheme.dark(
            primary: palette.accentGreen,
            surface: palette.paperBg,
            onSurface: palette.ink,
            error: palette.danger,
          )
        : ColorScheme.light(
            primary: palette.accentGreen,
            surface: palette.paperBg,
            onSurface: palette.ink,
            error: palette.danger,
          );

    return ThemeData(
      useMaterial3: true,
      fontFamily: uiFontFamily,
      brightness: palette.brightness,
      scaffoldBackgroundColor: palette.paperBg,
      colorScheme: colorScheme,
      extensions: [palette],
      appBarTheme: AppBarTheme(
        backgroundColor: palette.paperBg,
        foregroundColor: palette.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: uiFontFamily,
          color: palette.ink,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.paperBg,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.paperBg,
        titleTextStyle: TextStyle(
          fontFamily: uiFontFamily,
          color: palette.ink,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: TextStyle(
          fontFamily: uiFontFamily,
          color: palette.ink,
          fontSize: 15,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: palette.borderSubtle,
      ),
    );
  }

  static ThemeData get light => fromPalette(AppPalette.parchment);
}
