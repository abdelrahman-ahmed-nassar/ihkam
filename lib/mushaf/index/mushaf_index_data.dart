import 'package:qcf_quran_plus/qcf_quran_plus.dart' as quran;

import '../arabic_number.dart';
import '../mushaf_location.dart';

enum MushafIndexTab {
  surah('السورة', 'ابحث باسم السورة أو رقمها'),
  juz('الجزء', 'ابحث برقم الجزء'),
  page('الصفحة', 'ابحث برقم الصفحة'),
  quarter('الربع', 'ابحث برقم الربع');

  const MushafIndexTab(this.label, this.searchLabel);

  final String label;
  final String searchLabel;

  int currentNumber(MushafLocation location) => switch (this) {
    surah => location.surah,
    juz => location.juz,
    page => location.page,
    quarter => location.quarter,
  };
}

typedef MushafIndexEntry = ({int number, int page, String title});

final _entries = <MushafIndexTab, List<MushafIndexEntry>>{
  MushafIndexTab.surah: [
    for (var number = 1; number <= quran.totalSurahCount; number++)
      (
        number: number,
        page: quran.getPageNumber(number, 1),
        title: quran.getSurahNameArabic(number),
      ),
  ],
  MushafIndexTab.juz: [
    for (final section in quran.juz)
      (
        number: section['id'] as int,
        page: _juzStartPage(section),
        title: 'الجزء ${arabicNumber(section['id'] as int)}',
      ),
  ],
  MushafIndexTab.page: [
    for (var number = 1; number <= quran.totalPagesCount; number++)
      (number: number, page: number, title: arabicNumber(number)),
  ],
  MushafIndexTab.quarter: [
    for (final (index, verse) in quran.quarters.indexed)
      (
        number: index + 1,
        page: quran.getPageNumber(verse['surah']!, verse['ayah']!),
        title: 'الربع ${arabicNumber(index + 1)}',
      ),
  ],
};

int _juzStartPage(Map<String, dynamic> section) {
  final surah = (section['surahs'] as List<int>).first;
  final firstAyah = section['verses'][surah][0] as int;
  return quran.getPageNumber(surah, firstAyah);
}

final _digitsOnly = RegExp(r'^\d+$');
final _arabicDigits = RegExp('[٠-٩۰-۹]');

List<MushafIndexEntry> searchMushafIndex(MushafIndexTab tab, String query) {
  final entries = _entries[tab]!;
  final normalizedQuery = _normalizeIndexText(query);
  if (normalizedQuery.isEmpty) return entries;

  if (_digitsOnly.hasMatch(normalizedQuery)) {
    return entries
        .where((entry) => entry.number.toString() == normalizedQuery)
        .toList();
  }
  return entries
      .where(
        (entry) => _normalizeIndexText(entry.title).contains(normalizedQuery),
      )
      .toList();
}

String _normalizeIndexText(String value) => quran
    .normalizeArabicText(value.toLowerCase())
    .replaceAllMapped(_arabicDigits, (match) {
      final code = match[0]!.codeUnitAt(0);
      return (code >= 0x06F0 ? code - 0x06F0 : code - 0x0660).toString();
    });
