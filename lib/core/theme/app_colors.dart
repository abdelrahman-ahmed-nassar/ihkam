import 'package:flutter/material.dart';

/// Visual palette presets shown in the settings theme swatch picker.
enum AppThemeStyle {
  parchment(
    key: 'parchment',
    labelAr: 'ورقي',
    swatchColor: Color(0xFFF5EDE0),
  ),
  cream(
    key: 'cream',
    labelAr: 'كريمي',
    swatchColor: Color(0xFFFBF8EE),
  ),
  green(
    key: 'green',
    labelAr: 'أخضر',
    swatchColor: Color(0xFFE3F2E6),
  ),
  white(
    key: 'white',
    labelAr: 'أبيض',
    swatchColor: Color(0xFFFAFAFA),
  ),
  blue(
    key: 'blue',
    labelAr: 'أزرق',
    swatchColor: Color(0xFFDCEEF8),
  );

  final String key;
  final String labelAr;
  final Color swatchColor;

  const AppThemeStyle({
    required this.key,
    required this.labelAr,
    required this.swatchColor,
  });

  static AppThemeStyle fromKey(String? key) {
    return AppThemeStyle.values.firstWhere(
      (s) => s.key == key,
      orElse: () => AppThemeStyle.parchment,
    );
  }
}

/// Theme-aware paper, ink, accent, and Mushaf color tokens.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Brightness brightness;
  final Color paperBg;
  final Color cardBg;
  final Color ink;
  final Color mutedInk;
  final Color accentGreen;
  final Color borderSubtle;
  final Color selectionTint;
  final Color danger;
  final Color verseTextColor;
  final Color verseNumberColor;
  final ColorFilter? headerFrameFilter;
  final Color? headerFrameTint;

  const AppPalette({
    required this.brightness,
    required this.paperBg,
    required this.cardBg,
    required this.ink,
    required this.mutedInk,
    required this.accentGreen,
    required this.borderSubtle,
    required this.selectionTint,
    required this.danger,
    required this.verseTextColor,
    required this.verseNumberColor,
    this.headerFrameFilter,
    this.headerFrameTint,
  });

  bool get isDark => brightness == Brightness.dark;

  static const parchment = AppPalette(
    brightness: Brightness.light,
    paperBg: Color(0xFFFCF7EE),
    cardBg: Color(0xFFF3EDE2),
    ink: Color(0xFF4A4239),
    mutedInk: Color(0xFF7D7469),
    accentGreen: Color(0xFF5D6D36),
    borderSubtle: Color(0xFFDCD3C4),
    selectionTint: Color(0x555D6D36),
    danger: Color(0xFFD32F2F),
    verseTextColor: Color(0xFF000000),
    verseNumberColor: Color(0xFF8B4513),
  );

  static const cream = AppPalette(
    brightness: Brightness.light,
    paperBg: Color(0xFFFDFCF5),
    cardBg: Color(0xFFF3F1E4),
    ink: Color(0xFF3A3A2E),
    mutedInk: Color(0xFF727261),
    accentGreen: Color(0xFF5D6D36),
    borderSubtle: Color(0xFFDFDCC8),
    selectionTint: Color(0x555D6D36),
    danger: Color(0xFFD32F2F),
    verseTextColor: Color(0xFF000000),
    verseNumberColor: Color(0xFF5D6D36),
    headerFrameTint: Color(0xFFEAE8D5),
    headerFrameFilter: ColorFilter.mode(
      Color(0xFFEAE8D5),
      BlendMode.modulate,
    ),
  );

  static const green = AppPalette(
    brightness: Brightness.light,
    paperBg: Color(0xFFF2FBF4),
    cardBg: Color(0xFFE4F4E8),
    ink: Color(0xFF1E2D22),
    mutedInk: Color(0xFF5B7361),
    accentGreen: Color(0xFF2E7D4F),
    borderSubtle: Color(0xFFC6E2CD),
    selectionTint: Color(0x552E7D4F),
    danger: Color(0xFFD32F2F),
    verseTextColor: Color(0xFF000000),
    verseNumberColor: Color(0xFF2E7D4F),
    headerFrameTint: Color(0xFFC5E3CC),
    headerFrameFilter: ColorFilter.mode(
      Color(0xFFC5E3CC),
      BlendMode.modulate,
    ),
  );

  static const white = AppPalette(
    brightness: Brightness.light,
    paperBg: Color(0xFFFFFFFF),
    cardBg: Color(0xFFF4F3F6),
    ink: Color(0xFF1E1E1E),
    mutedInk: Color(0xFF6E6A73),
    accentGreen: Color(0xFF6B538C),
    borderSubtle: Color(0xFFE2DFE6),
    selectionTint: Color(0x556B538C),
    danger: Color(0xFFD32F2F),
    verseTextColor: Color(0xFF000000),
    verseNumberColor: Color(0xFF8B5E3C),
    headerFrameTint: Color(0xFFE6DCEB),
    headerFrameFilter: ColorFilter.mode(
      Color(0xFFE6DCEB),
      BlendMode.modulate,
    ),
  );

  static const blue = AppPalette(
    brightness: Brightness.light,
    paperBg: Color(0xFFEDF6FC),
    cardBg: Color(0xFFE0EEF7),
    ink: Color(0xFF1D2B36),
    mutedInk: Color(0xFF5D7282),
    accentGreen: Color(0xFF2B6CB0),
    borderSubtle: Color(0xFFC5DCEB),
    selectionTint: Color(0x552B6CB0),
    danger: Color(0xFFD32F2F),
    verseTextColor: Color(0xFF000000),
    verseNumberColor: Color(0xFF2B6CB0),
    headerFrameTint: Color(0xFFBFDDF2),
    headerFrameFilter: ColorFilter.mode(
      Color(0xFFBFDDF2),
      BlendMode.modulate,
    ),
  );

  static const night = AppPalette(
    brightness: Brightness.dark,
    paperBg: Color(0xFF000000),
    cardBg: Color(0xFF161616),
    ink: Color(0xFFF2F2F2),
    mutedInk: Color(0xFF9E9E9E),
    accentGreen: Color(0xFF8FA84E),
    borderSubtle: Color(0xFF2C2C2C),
    selectionTint: Color(0x558FA84E),
    danger: Color(0xFFEF5350),
    verseTextColor: Color(0xFFF5F5F5),
    verseNumberColor: Color(0xFFD0D0D0),
    headerFrameFilter: ColorFilter.matrix(<double>[
      -0.2126, -0.7152, -0.0722, 0, 210,
      -0.2126, -0.7152, -0.0722, 0, 210,
      -0.2126, -0.7152, -0.0722, 0, 210,
      0, 0, 0, 1, 0,
    ]),
  );

  static AppPalette resolve({
    required AppThemeStyle style,
    required bool isNightMode,
  }) {
    if (isNightMode) return night;
    switch (style) {
      case AppThemeStyle.blue:
        return blue;
      case AppThemeStyle.white:
        return white;
      case AppThemeStyle.green:
        return green;
      case AppThemeStyle.cream:
        return cream;
      case AppThemeStyle.parchment:
        return parchment;
    }
  }

  @override
  AppPalette copyWith({
    Brightness? brightness,
    Color? paperBg,
    Color? cardBg,
    Color? ink,
    Color? mutedInk,
    Color? accentGreen,
    Color? borderSubtle,
    Color? selectionTint,
    Color? danger,
    Color? verseTextColor,
    Color? verseNumberColor,
    ColorFilter? headerFrameFilter,
    Color? headerFrameTint,
  }) {
    return AppPalette(
      brightness: brightness ?? this.brightness,
      paperBg: paperBg ?? this.paperBg,
      cardBg: cardBg ?? this.cardBg,
      ink: ink ?? this.ink,
      mutedInk: mutedInk ?? this.mutedInk,
      accentGreen: accentGreen ?? this.accentGreen,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      selectionTint: selectionTint ?? this.selectionTint,
      danger: danger ?? this.danger,
      verseTextColor: verseTextColor ?? this.verseTextColor,
      verseNumberColor: verseNumberColor ?? this.verseNumberColor,
      headerFrameFilter: headerFrameFilter ?? this.headerFrameFilter,
      headerFrameTint: headerFrameTint ?? this.headerFrameTint,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      paperBg: Color.lerp(paperBg, other.paperBg, t)!,
      cardBg: Color.lerp(cardBg, other.cardBg, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      mutedInk: Color.lerp(mutedInk, other.mutedInk, t)!,
      accentGreen: Color.lerp(accentGreen, other.accentGreen, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      selectionTint: Color.lerp(selectionTint, other.selectionTint, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      verseTextColor: Color.lerp(verseTextColor, other.verseTextColor, t)!,
      verseNumberColor:
          Color.lerp(verseNumberColor, other.verseNumberColor, t)!,
      headerFrameFilter: t < 0.5 ? headerFrameFilter : other.headerFrameFilter,
      headerFrameTint: Color.lerp(headerFrameTint, other.headerFrameTint, t),
    );
  }
}

/// Accessor for the active [AppPalette] from [BuildContext].
abstract final class AppColors {
  static AppPalette of(BuildContext context) {
    return Theme.of(context).extension<AppPalette>() ?? AppPalette.parchment;
  }
}
