/// Normalizes Arabic text and converts Arabic-Indic digits to Western digits
/// for forgiving search matching.
String normalizeArabicForSearch(String input) {
  const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
  var out = input.trim().toLowerCase();
  for (var i = 0; i < arabicDigits.length; i++) {
    out = out.replaceAll(arabicDigits[i], '$i');
  }
  return out
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي');
}
