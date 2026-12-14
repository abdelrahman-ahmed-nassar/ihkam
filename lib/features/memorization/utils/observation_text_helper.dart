import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/qcf_text_helper.dart';
import '../models/memorization_observation.dart';

export '../../../core/quran/qcf_text_helper.dart' show qcfPageFont;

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
      final glyphs = extractQcfGlyphs(s, v);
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
