import 'package:flutter/material.dart';

/// Classification of a memorization observation recorded during recitation.
enum ObservationType {
  mistake(
    key: 'mistake',
    labelAr: 'خطأ',
    markerColor: Color(0x55E53935),
    swatchColor: Color(0xFFD32F2F),
  ),
  hesitation(
    key: 'hesitation',
    labelAr: 'تردد',
    markerColor: Color(0x551E88E5),
    swatchColor: Color(0xFF1976D2),
  ),
  tajweed(
    key: 'tajweed',
    labelAr: 'تجويد',
    markerColor: Color(0x55FB8C00),
    swatchColor: Color(0xFFF57C00),
  ),
  mutashabihat(
    key: 'mutashabihat',
    labelAr: 'متشابهات',
    markerColor: Color(0x558E24AA),
    swatchColor: Color(0xFF7B1FA2),
  );

  final String key;
  final String labelAr;
  final Color markerColor;
  final Color swatchColor;

  const ObservationType({
    required this.key,
    required this.labelAr,
    required this.markerColor,
    required this.swatchColor,
  });

  /// Predefined highlight color graded by [repeatCount] (1..5+) so chronic
  /// spots stand out while preserving QCF text readability.
  Color gradedMarkerColor(int repeatCount) {
    final alpha = switch (repeatCount) {
      <= 1 => 0.18,
      2 => 0.30,
      <= 4 => 0.42,
      _ => 0.55,
    };
    return swatchColor.withValues(alpha: alpha);
  }

  /// Predefined underline color graded by [repeatCount].
  Color gradedUnderlineColor(int repeatCount) {
    if (repeatCount <= 1) return swatchColor;
    return Color.lerp(swatchColor, const Color(0xFF000000), 0.12 * (repeatCount.clamp(2, 5) - 1)) ??
        swatchColor;
  }

  /// Predefined text color graded by [repeatCount] for text-coloring mode.
  Color gradedTextColor(int repeatCount) => gradedUnderlineColor(repeatCount);

  /// Predefined underline thickness graded by [repeatCount].
  double gradedUnderlineWidth(int repeatCount) {
    return switch (repeatCount) {
      <= 1 => 2.0,
      2 => 2.5,
      <= 4 => 3.2,
      _ => 3.8,
    };
  }

  static ObservationType fromKey(String key) {
    return ObservationType.values.firstWhere(
      (t) => t.key == key,
      orElse: () => ObservationType.mistake,
    );
  }
}
