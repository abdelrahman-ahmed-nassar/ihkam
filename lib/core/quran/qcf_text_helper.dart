import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

final Map<int, String> _qcfVerseCache = {};
final Map<int, String> _uthmaniVerseCache = {};

int _ayahLookupKey(int surah, int verse) => surah * 1000 + verse;

/// Cached wrapper around `qcf_quran`'s public [getVerseQCF].
String getVerseQCFFast(int surah, int verse, {bool verseEndSymbol = true}) {
  final key = _ayahLookupKey(surah, verse);
  final qcfData = _qcfVerseCache.putIfAbsent(
    key,
    () => getVerseQCF(surah, verse, verseEndSymbol: true),
  );
  if (verseEndSymbol) return qcfData;
  final endsWithNewline = qcfData.endsWith('\n');
  return qcfData.substring(0, qcfData.length - (endsWithNewline ? 2 : 1));
}

/// Cached wrapper around `qcf_quran`'s public [getVerse] (without verse-end symbol).
String getVerseFast(int surah, int verse) {
  return _uthmaniVerseCache.putIfAbsent(
    _ayahLookupKey(surah, verse),
    () => getVerse(surah, verse, verseEndSymbol: false),
  );
}

/// 0-based inclusive word index range `[start, end]` within an ayah.
@immutable
class WordIndexRange {
  final int start;
  final int end;

  const WordIndexRange(this.start, this.end);

  bool contains(int index) => index >= start && index <= end;
}

/// Returns the QCF font family name for a 1-based Mushaf [pageNumber].
String qcfPageFont(int pageNumber) =>
    "QCF_P${pageNumber.toString().padLeft(3, '0')}";

/// Extracts individual QCF glyph strings for ([surah], [verse]), skipping
/// line-break runes (`\n`).
List<String> extractQcfGlyphs(int surah, int verse) {
  final qcfText = getVerseQCFFast(surah, verse, verseEndSymbol: false);
  return <String>[
    for (final rune in qcfText.runes)
      if (rune != 0x0A) String.fromCharCode(rune),
  ];
}

/// Builds QCF [InlineSpan]s for ([surah], [verse]), highlighting any glyph whose
/// index falls within [highlightRanges]. When [mapWordRangesToGlyphs] is true,
/// [highlightRanges] are treated as 0-based Uthmani word indices and mapped to
/// QCF glyph indices; set to false when [highlightRanges] are already QCF glyph
/// indices (such as [MemorizationObservation] ranges).
List<InlineSpan> buildHighlightedAyahSpans({
  required int surah,
  required int verse,
  required List<WordIndexRange> highlightRanges,
  required Color highlightColor,
  bool includeVerseEnd = true,
  bool mapWordRangesToGlyphs = true,
}) {
  final glyphs = extractQcfGlyphs(surah, verse);
  final glyphRanges = mapWordRangesToGlyphs
      ? mapUthmaniWordRangesToQcfGlyphRanges(
          surah: surah,
          verse: verse,
          glyphCount: glyphs.length,
          wordRanges: highlightRanges,
        )
      : highlightRanges;
  final spans = <InlineSpan>[];

  for (var i = 0; i < glyphs.length; i++) {
    final highlighted = glyphRanges.any((r) => r.contains(i));
    spans.add(
      TextSpan(
        text: glyphs[i],
        style: highlighted ? TextStyle(backgroundColor: highlightColor) : null,
      ),
    );
  }

  if (includeVerseEnd) {
    spans.add(TextSpan(text: getVerseNumberQCF(surah, verse)));
  }
  return spans;
}

/// Maps 0-based Uthmani word index ranges (such as QUL Mutashabihat ranges)
/// to 0-based QCF glyph index ranges, accounting for standalone QCF waqf,
/// sajdah, and Rub-el-Hizb glyphs that QUL does not count as separate words.
List<WordIndexRange> mapUthmaniWordRangesToQcfGlyphRanges({
  required int surah,
  required int verse,
  required int glyphCount,
  required List<WordIndexRange> wordRanges,
}) {
  if (wordRanges.isEmpty || glyphCount <= 0) return const [];

  final words = getVerseFast(surah, verse)
      .split(' ')
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty || words.length == glyphCount) {
    return wordRanges;
  }

  final wordToGlyph = List<int>.filled(words.length, 0);
  var gIdx = 0;
  final remainingExtra = <int>[];
  for (final w in words) {
    var extra = 0;
    for (final rune in w.runes) {
      if (_isExtraQcfGlyphRune(rune)) extra++;
    }
    remainingExtra.add(extra);
  }

  for (var i = 0; i < words.length; i++) {
    final w = words[i];
    if (w.runes.isNotEmpty && w.runes.first == 0x06DE && gIdx + 1 < glyphCount) {
      // Rub el Hizb (۞) is rendered as its own leading QCF glyph.
      gIdx++;
    }

    wordToGlyph[i] = gIdx.clamp(0, glyphCount - 1);
    if (gIdx < glyphCount) {
      gIdx++;
    }

    // Trailing waqf/sajdah marks are separate glyphs in QCF, unless skipping
    // would leave fewer glyphs than remaining words.
    final trailingMarks =
        remainingExtra[i] - (w.runes.isNotEmpty && w.runes.first == 0x06DE ? 1 : 0);
    final remainingWords = words.length - 1 - i;
    if (trailingMarks > 0 && gIdx + trailingMarks + remainingWords <= glyphCount) {
      gIdx += trailingMarks;
    }
  }

  return [
    for (final r in wordRanges)
      WordIndexRange(
        wordToGlyph[r.start.clamp(0, words.length - 1)],
        wordToGlyph[r.end.clamp(0, words.length - 1)],
      ),
  ];
}

bool _isExtraQcfGlyphRune(int rune) =>
    (rune >= 0x06D6 && rune <= 0x06DC) || rune == 0x06DE || rune == 0x06E9;

/// Standard QCF base font size (dp) before viewport scaling.
const double qcfBaseFontSize = 23.1;
