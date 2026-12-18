/// Visual presentation mode for memorization observations on the Mushaf page.
enum ObservationDisplayMode {
  off(key: 'off', labelAr: 'إيقاف'),
  markers(key: 'markers', labelAr: 'تظليل'),
  textColor(key: 'text_color', labelAr: 'تلوين'),
  underline(key: 'underline', labelAr: 'تسطير');

  final String key;
  final String labelAr;

  const ObservationDisplayMode({
    required this.key,
    required this.labelAr,
  });

  static ObservationDisplayMode fromKey(String key) {
    return ObservationDisplayMode.values.firstWhere(
      (m) => m.key == key,
      orElse: () => ObservationDisplayMode.textColor,
    );
  }
}
