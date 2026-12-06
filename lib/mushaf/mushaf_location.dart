import 'package:qcf_quran_plus/qcf_quran_plus.dart';

class MushafLocation {
  factory MushafLocation(int page) {
    final firstVerseRange = getPageData(page).first as Map<String, int>;
    final surah = firstVerseRange['surah']!;
    final ayah = firstVerseRange['start']!;
    return MushafLocation._(
      page: page,
      surah: surah,
      juz: getJuzNumber(surah, ayah),
      quarter: getQuarterNumber(surah, ayah),
    );
  }

  const MushafLocation._({
    required this.page,
    required this.surah,
    required this.juz,
    required this.quarter,
  });

  final int page;
  final int surah;
  final int juz;
  final int quarter;

  int get quarterInJuz => (quarter - 1) % 8 + 1;
}
