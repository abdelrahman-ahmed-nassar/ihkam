import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/quran_metadata.dart';
import '../models/memorization_observation.dart';
import 'observation_text_helper.dart';

/// Builds the QCF prompt [InlineSpan]s shown on the front of a flashcard.
/// - Mid-ayah (`wordIndex > 2`): shows the preceding words of the same ayah.
/// - Start of ayah (`wordIndex <= 2`, including `۞` ornament at index 0):
///   includes the end of the previous ayah (when available) as the recall cue.
List<InlineSpan> buildFlashcardPromptSpans(MemorizationObservation observation) {
  final start = observation.start;
  final spans = <InlineSpan>[];

  // Include previous ayah cue when observation is at/near the start of an ayah
  // (e.g. wordIndex 0, or wordIndex 1 right after a Rub-el-Hizb ۞ mark).
  if (start.wordIndex <= 2 && observation.startGlobalAyah > 1) {
    final prev = ayahFromGlobalId(observation.startGlobalAyah - 1);
    final prevPage = getPageNumber(prev.surah, prev.verse);
    final prevQcf = getVerseQCF(prev.surah, prev.verse, verseEndSymbol: false);
    final prevGlyphs = <String>[
      for (final r in prevQcf.runes)
        if (r != 0x0A) String.fromCharCode(r),
    ];

    const maxTailGlyphs = 12;
    final trimmed = prevGlyphs.length > maxTailGlyphs;
    final tail = trimmed
        ? prevGlyphs.sublist(prevGlyphs.length - maxTailGlyphs).join()
        : prevGlyphs.join();

    if (trimmed) {
      spans.add(
        const TextSpan(
          text: '… ',
          style: TextStyle(fontSize: 18),
        ),
      );
    }
    spans.add(
      TextSpan(
        text: '$tail${getVerseNumberQCF(prev.surah, prev.verse)} ',
        style: TextStyle(
          fontFamily: qcfPageFont(prevPage),
          package: 'qcf_quran',
          fontSize: 24,
          height: 1.7,
        ),
      ),
    );
  }

  if (start.wordIndex > 0) {
    final qcfText = getVerseQCF(start.surah, start.verse, verseEndSymbol: false);
    final glyphs = <String>[
      for (final r in qcfText.runes)
        if (r != 0x0A) String.fromCharCode(r),
    ];
    final prefixCount = start.wordIndex.clamp(0, glyphs.length);
    final prefix = glyphs.take(prefixCount).join();
    if (prefix.isNotEmpty) {
      spans.add(
        TextSpan(
          text: prefix,
          style: TextStyle(
            fontFamily: qcfPageFont(observation.pageNumber),
            package: 'qcf_quran',
            fontSize: 24,
            height: 1.7,
          ),
        ),
      );
    }
  }

  if (spans.isEmpty) {
    spans.add(
      const TextSpan(
        text: '[ ابدأ من أول الآية ]',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    );
  } else {
    spans.add(
      const TextSpan(
        text: '  [ • • • ]',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
    );
  }

  return spans;
}

/// Builds the QCF answer [InlineSpan]s shown on the back of a flashcard,
/// highlighting the observed words inside the full ayah(s).
List<InlineSpan> buildFlashcardAnswerSpans(
  MemorizationObservation observation,
) {
  final spans = <InlineSpan>[];
  final start = observation.start;
  final end = observation.end;
  final font = qcfPageFont(observation.pageNumber);

  for (var s = start.surah; s <= end.surah; s++) {
    final firstVerse = (s == start.surah) ? start.verse : 1;
    final lastVerse = (s == end.surah) ? end.verse : getVerseCount(s);

    for (var v = firstVerse; v <= lastVerse; v++) {
      final qcfText = getVerseQCF(s, v, verseEndSymbol: false);
      var wordIdx = 0;
      for (final rune in qcfText.runes) {
        if (rune == 0x0A) continue;
        final pos = WordPosition(surah: s, verse: v, wordIndex: wordIdx);
        final isMarked = observation.contains(pos);
        spans.add(
          TextSpan(
            text: String.fromCharCode(rune),
            style: TextStyle(
              fontFamily: font,
              package: 'qcf_quran',
              fontSize: 24,
              height: 1.7,
              backgroundColor: isMarked ? observation.type.markerColor : null,
            ),
          ),
        );
        wordIdx += 1;
      }
      spans.add(
        TextSpan(
          text: '${getVerseNumberQCF(s, v)} ',
          style: TextStyle(
            fontFamily: font,
            package: 'qcf_quran',
            fontSize: 24,
            height: 1.7,
          ),
        ),
      );
    }
  }

  return spans;
}
