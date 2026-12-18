import 'package:qcf_quran/qcf_quran.dart';

/// Shared Arabic-Indic display formatters for Surahs, ayahs, and dates.
abstract final class ArabicFormatters {
  /// Formats `سورة • آية N` (or `N-M` when [endVerse] differs from [verse]).
  static String surahAyahLabel(int surah, int verse, {int? endVerse}) {
    final surahName = getSurahNameArabic(surah);
    final verseLabel = endVerse != null && endVerse != verse
        ? '${convertToArabicNumber('$verse')}-${convertToArabicNumber('$endVerse')}'
        : convertToArabicNumber('$verse');
    return '$surahName • آية $verseLabel';
  }

  /// Formats a Surah range (`الفاتحة` or `البقرة — آل عمران`), or empty string
  /// when [startSurah] is null.
  static String surahRangeLabel(int? startSurah, int? endSurah) {
    if (startSurah == null) return '';
    if (endSurah == null || endSurah == startSurah) {
      return getSurahNameArabic(startSurah);
    }
    return '${getSurahNameArabic(startSurah)} — ${getSurahNameArabic(endSurah)}';
  }

  /// Formats a date as `YYYY/M/D` in Arabic-Indic digits.
  static String numericDate(DateTime date) {
    return '${convertToArabicNumber('${date.year}')}/'
        '${convertToArabicNumber('${date.month}')}/'
        '${convertToArabicNumber('${date.day}')}';
  }

  /// Formats a calendar date as `اليوم`, `أمس`, or `YYYY/M/D` in Arabic-Indic digits.
  static String relativeDate(DateTime date, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'اليوم';
    if (diff == 1) return 'أمس';
    return numericDate(date);
  }
}
