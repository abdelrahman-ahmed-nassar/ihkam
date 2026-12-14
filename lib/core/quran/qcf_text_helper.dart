import 'package:qcf_quran/qcf_quran.dart';

/// Returns the QCF font family name for a 1-based Mushaf [pageNumber].
String qcfPageFont(int pageNumber) =>
    "QCF_P${pageNumber.toString().padLeft(3, '0')}";

/// Extracts individual QCF glyph strings for ([surah], [verse]), skipping
/// line-break runes (`\n`).
List<String> extractQcfGlyphs(int surah, int verse) {
  final qcfText = getVerseQCF(surah, verse, verseEndSymbol: false);
  return <String>[
    for (final rune in qcfText.runes)
      if (rune != 0x0A) String.fromCharCode(rune),
  ];
}
