import 'package:qcf_quran/qcf_quran.dart';

import '../models/memorization_observation.dart';

/// Returns the QCF font family name for a 1-based Mushaf [pageNumber].
String qcfPageFont(int pageNumber) =>
    "QCF_P${pageNumber.toString().padLeft(3, '0')}";

/// Extracts the exact QCF glyph string for [observation]'s word range so the
/// displayed snippet matches the marked words on the Mushaf 1:1.
String extractObservationQcfSnippet(MemorizationObservation observation) {
  final buffer = StringBuffer();
  final start = observation.start;
  final end = observation.end;

  for (var s = start.surah; s <= end.surah; s++) {
    final firstVerse = (s == start.surah) ? start.verse : 1;
    final lastVerse = (s == end.surah) ? end.verse : getVerseCount(s);

    for (var v = firstVerse; v <= lastVerse; v++) {
      final qcfText = getVerseQCF(s, v, verseEndSymbol: false);
      final glyphs = <String>[
        for (final rune in qcfText.runes)
          if (rune != 0x0A) String.fromCharCode(rune),
      ];
      if (glyphs.isEmpty) continue;

      final fromIdx = (s == start.surah && v == start.verse)
          ? start.wordIndex.clamp(0, glyphs.length - 1)
          : 0;
      final toIdx = (s == end.surah && v == end.verse)
          ? end.wordIndex.clamp(fromIdx, glyphs.length - 1)
          : glyphs.length - 1;

      for (var i = fromIdx; i <= toIdx; i++) {
        buffer.write(glyphs[i]);
      }

      if (s < end.surah || v < lastVerse) {
        buffer.write(getVerseNumberQCF(s, v));
      }
    }
  }

  return buffer.toString();
}

/// Extracts plain Uthmani text of the verses covered by [observation] for
/// Arabic search matching.
String extractObservationSearchText(MemorizationObservation observation) {
  final verses = <String>[];
  final start = observation.start;
  final end = observation.end;

  for (var s = start.surah; s <= end.surah; s++) {
    final firstVerse = (s == start.surah) ? start.verse : 1;
    final lastVerse = (s == end.surah) ? end.verse : getVerseCount(s);
    for (var v = firstVerse; v <= lastVerse; v++) {
      verses.add(getVerse(s, v, verseEndSymbol: false));
    }
  }

  return verses.join(' ');
}
