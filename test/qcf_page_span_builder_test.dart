import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ihkam/core/quran/qcf_text_helper.dart';
import 'package:ihkam/features/mushaf/utils/qcf_page_span_builder.dart';
import 'package:qcf_quran/qcf_quran.dart';

void main() {
  testWidgets(
    'buildQcfPageSpans preserves trailing newlines after ayah markers and keeps offsets aligned',
    (tester) async {
      late ({
        List<InlineSpan> spans,
        List<WordSpanEntry> wordEntries,
        List<WordSpanEntry> verseEndEntries,
      }) built;

      final pageData = QcfPageData.forPage(194);
      final v41 = pageData.verses.firstWhere((v) => v.surah == 9 && v.verse == 41);
      final v43 = pageData.verses.firstWhere((v) => v.surah == 9 && v.verse == 43);
      expect(v41.hasTrailingNewline, isTrue);
      expect(v43.hasTrailingNewline, isTrue);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              built = buildQcfPageSpans(
                context: context,
                pageData: pageData,
                theme: const QcfThemeData(),
                sp: 1.0,
                h: 1.0,
                wordHighlightStyle: (_) => null,
                verseEndHighlightStyle: (_, _, _) => null,
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      final plainText = TextSpan(children: built.spans).toPlainText();

      // Verify the newline appears immediately after verse 41 and 43 markers.
      final v41End = built.verseEndEntries.firstWhere(
        (e) => e.position.surah == 9 && e.position.verse == 41,
      );
      expect(plainText[v41End.endOffset], '\n');

      final v43End = built.verseEndEntries.firstWhere(
        (e) => e.position.surah == 9 && e.position.verse == 43,
      );
      expect(plainText[v43End.endOffset], '\n');

      // Verify all word and verse-end offsets still match the flattened text.
      for (final entry in built.wordEntries) {
        final slice = plainText.substring(entry.startOffset, entry.endOffset);
        expect(slice.trim(), isNotEmpty);
        expect(slice, isNot('\n'));
      }
      for (final entry in built.verseEndEntries) {
        final slice = plainText.substring(entry.startOffset, entry.endOffset);
        expect(slice, isNotEmpty);
        expect(slice, isNot('\n'));
      }
    },
  );

  testWidgets(
    'buildQcfPageSpans skips trailing newline on last verse of page and before surah header',
    (tester) async {
      // Page 341 ends with 22:78 which has a trailing '\n' in qcfData.
      final page341 = QcfPageData.forPage(341);
      expect(page341.verses.last.hasTrailingNewline, isTrue);

      // Page 577 has 74:56 (trailing '\n') right before 75:1 (surah header).
      final page577 = QcfPageData.forPage(577);
      final v74_56 = page577.verses.firstWhere(
        (v) => v.surah == 74 && v.verse == 56,
      );
      expect(v74_56.hasTrailingNewline, isTrue);

      late List<InlineSpan> spans341;
      late ({
        List<InlineSpan> spans,
        List<WordSpanEntry> wordEntries,
        List<WordSpanEntry> verseEndEntries,
      }) built577;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              spans341 = buildQcfPageSpans(
                context: context,
                pageData: page341,
                theme: const QcfThemeData(),
                sp: 1.0,
                h: 1.0,
                wordHighlightStyle: (_) => null,
                verseEndHighlightStyle: (_, _, _) => null,
              ).spans;
              built577 = buildQcfPageSpans(
                context: context,
                pageData: page577,
                theme: const QcfThemeData(),
                sp: 1.0,
                h: 1.0,
                wordHighlightStyle: (_) => null,
                verseEndHighlightStyle: (_, _, _) => null,
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(TextSpan(children: spans341).toPlainText().endsWith('\n'), isFalse);

      final v74End = built577.verseEndEntries.firstWhere(
        (e) => e.position.surah == 74 && e.position.verse == 56,
      );
      final plain577 = TextSpan(children: built577.spans).toPlainText();
      // Next character is the placeholder '\uFFFC' for HeaderWidget, not '\n'.
      expect(plain577[v74End.endOffset], isNot('\n'));
    },
  );

  test('QcfPageData.forPage caches page instances and handles invalid bounds', () {
    final first = QcfPageData.forPage(194);
    final second = QcfPageData.forPage(194);
    expect(identical(first, second), isTrue);

    final invalid = QcfPageData.forPage(0);
    expect(invalid.verses, isEmpty);
  });

  testWidgets(
    'buildQcfPageSpans coalesces consecutive unstyled glyphs while preserving word offsets',
    (tester) async {
      final pageData = QcfPageData.forPage(3);
      late ({
        List<InlineSpan> spans,
        List<WordSpanEntry> wordEntries,
        List<WordSpanEntry> verseEndEntries,
      }) unstyled;
      late ({
        List<InlineSpan> spans,
        List<WordSpanEntry> wordEntries,
        List<WordSpanEntry> verseEndEntries,
      }) styled;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              unstyled = buildQcfPageSpans(
                context: context,
                pageData: pageData,
                theme: const QcfThemeData(),
                sp: 1.0,
                h: 1.0,
                wordHighlightStyle: (_) => null,
                verseEndHighlightStyle: (_, _, _) => null,
              );
              styled = buildQcfPageSpans(
                context: context,
                pageData: pageData,
                theme: const QcfThemeData(),
                sp: 1.0,
                h: 1.0,
                wordHighlightStyle: (pos) => pos.wordIndex == 0
                    ? const TextStyle(backgroundColor: Colors.amber)
                    : null,
                verseEndHighlightStyle: (_, _, _) => null,
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      // Coalescing dramatically reduces span count below total word count.
      expect(unstyled.wordEntries.length, greaterThan(50));
      expect(unstyled.spans.length, lessThan(unstyled.wordEntries.length ~/ 2));

      // Plain text and hit-test offsets match identically with or without styling.
      final plainUnstyled = TextSpan(children: unstyled.spans).toPlainText();
      final plainStyled = TextSpan(children: styled.spans).toPlainText();
      expect(plainUnstyled, plainStyled);
      expect(unstyled.wordEntries.length, styled.wordEntries.length);
      for (var i = 0; i < unstyled.wordEntries.length; i++) {
        final u = unstyled.wordEntries[i];
        final s = styled.wordEntries[i];
        expect(u.startOffset, s.startOffset);
        expect(u.endOffset, s.endOffset);
        expect(u.position, s.position);
      }
    },
  );

  test('getVerseQCFFast and getVerseFast match qcf_quran lookups', () {
    for (final (surah, verse) in [(1, 1), (2, 255), (9, 41), (78, 1), (114, 6)]) {
      expect(
        getVerseQCFFast(surah, verse, verseEndSymbol: true),
        getVerseQCF(surah, verse, verseEndSymbol: true),
      );
      expect(
        getVerseQCFFast(surah, verse, verseEndSymbol: false),
        getVerseQCF(surah, verse, verseEndSymbol: false),
      );
      expect(
        getVerseFast(surah, verse),
        getVerse(surah, verse, verseEndSymbol: false),
      );
    }
  });
}
