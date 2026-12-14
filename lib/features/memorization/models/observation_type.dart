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

  static ObservationType fromKey(String key) {
    return ObservationType.values.firstWhere(
      (t) => t.key == key,
      orElse: () => ObservationType.mistake,
    );
  }
}
