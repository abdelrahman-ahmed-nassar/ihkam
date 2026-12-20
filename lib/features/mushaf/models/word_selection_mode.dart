/// Interaction mode for selecting words on a Mushaf page to record an
/// observation.
enum WordSelectionMode {
  tapHandles(
    key: 'tap_handles',
    labelAr: 'الضغط والمقابض',
    descriptionAr: 'اضغط على أي كلمة لإظهار مقابض التحديد والشريط العائم',
  ),
  longPress(
    key: 'long_press',
    labelAr: 'الضغط المطول والسحب',
    descriptionAr: 'اضغط مطولاً واسحب على الكلمات لتسجيل موضع',
  );

  final String key;
  final String labelAr;
  final String descriptionAr;

  const WordSelectionMode({
    required this.key,
    required this.labelAr,
    required this.descriptionAr,
  });

  static WordSelectionMode fromKey(String? key) {
    return WordSelectionMode.values.firstWhere(
      (m) => m.key == key,
      orElse: () => WordSelectionMode.tapHandles,
    );
  }
}
