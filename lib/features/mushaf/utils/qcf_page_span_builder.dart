import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/qcf_text_helper.dart';
import '../../../core/quran/word_position.dart';

/// Maps a UTF-16 offset range in the flattened page [TextSpan] to a [WordPosition].
class WordSpanEntry {
  final int startOffset;
  final int endOffset;
  final WordPosition position;

  const WordSpanEntry({
    required this.startOffset,
    required this.endOffset,
    required this.position,
  });
}

/// Precomputed QCF glyphs for a single verse on a page.
class QcfPageVerse {
  final int surah;
  final int verse;
  final bool showHeaderAndBasmala;
  final bool isFirstVerseOnPage;
  final List<String> tokens;
  final String verseNumberQcf;
  final bool hasTrailingNewline;

  const QcfPageVerse({
    required this.surah,
    required this.verse,
    required this.showHeaderAndBasmala,
    required this.isFirstVerseOnPage,
    required this.tokens,
    required this.verseNumberQcf,
    this.hasTrailingNewline = false,
  });
}

/// Static QCF page data cached once per [pageNumber] to avoid repeated
/// O(6236) scans of `quranText` during drag selection.
class QcfPageData {
  static final Map<int, QcfPageData> _cache = {};
  static final Set<int> _warmedFonts = {};

  final int pageNumber;
  final String pageFont;
  final List<QcfPageVerse> verses;

  const QcfPageData({
    required this.pageNumber,
    required this.pageFont,
    required this.verses,
  });

  factory QcfPageData.forPage(int pageNumber) {
    if (pageNumber < 1 || pageNumber > totalPagesCount) {
      return QcfPageData(
        pageNumber: pageNumber,
        pageFont: '',
        verses: const [],
      );
    }
    return _cache.putIfAbsent(pageNumber, () => _buildForPage(pageNumber));
  }

  /// Precomputes [QcfPageData] and triggers async font loading for
  /// [pageNumber] so upcoming swipes do not stall on first mount.
  static void prewarm(int pageNumber) {
    if (pageNumber < 1 || pageNumber > totalPagesCount) return;
    final data = QcfPageData.forPage(pageNumber);
    if (!_warmedFonts.add(pageNumber)) return;
    final sample = data.verses.isNotEmpty && data.verses.first.tokens.isNotEmpty
        ? data.verses.first.tokens.first
        : '\u0020';
    final painter = TextPainter(
      text: TextSpan(
        text: sample,
        style: TextStyle(
          fontFamily: data.pageFont,
          package: 'qcf_quran',
          fontSize: 20,
        ),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    painter.dispose();
  }

  static QcfPageData _buildForPage(int pageNumber) {
    final ranges = getPageData(pageNumber);
    final pageFont = qcfPageFont(pageNumber);
    final verses = <QcfPageVerse>[];
    final firstStart =
        ranges.isNotEmpty ? int.parse(ranges[0]['start'].toString()) : -1;

    for (final r in ranges) {
      final surah = int.parse(r['surah'].toString());
      final start = int.parse(r['start'].toString());
      final end = int.parse(r['end'].toString());

      for (int v = start; v <= end; v++) {
        final rawQcf = getVerseQCF(surah, v, verseEndSymbol: true);
        final hasTrailingNewline = rawQcf.endsWith('\n');
        final withoutNewline = hasTrailingNewline
            ? rawQcf.substring(0, rawQcf.length - 1)
            : rawQcf;
        final verseNumberQcf = withoutNewline.isNotEmpty
            ? withoutNewline.substring(withoutNewline.length - 1)
            : '';
        final qcfText = withoutNewline.isNotEmpty
            ? withoutNewline.substring(0, withoutNewline.length - 1)
            : '';
        final tokens = <String>[
          for (final rune in qcfText.runes) String.fromCharCode(rune),
        ];
        verses.add(
          QcfPageVerse(
            surah: surah,
            verse: v,
            showHeaderAndBasmala: v == start && v == 1,
            isFirstVerseOnPage: r == ranges.first && v == firstStart,
            tokens: tokens,
            verseNumberQcf: verseNumberQcf,
            hasTrailingNewline: hasTrailingNewline,
          ),
        );
      }
    }

    return QcfPageData(
      pageNumber: pageNumber,
      pageFont: pageFont,
      verses: verses,
    );
  }
}

/// Builds per-word QCF [InlineSpan]s and hit-test [WordSpanEntry] offsets from
/// cached [pageData].
({
  List<InlineSpan> spans,
  List<WordSpanEntry> wordEntries,
  List<WordSpanEntry> verseEndEntries,
}) buildQcfPageSpans({
  required BuildContext context,
  required QcfPageData pageData,
  required QcfThemeData theme,
  required double sp,
  required double h,
  required TextStyle? Function(WordPosition pos) wordHighlightStyle,
  required TextStyle? Function(int surah, int verse, int wordCount)
      verseEndHighlightStyle,
}) {
  final screenSize = MediaQuery.of(context).size;
  final spans = <InlineSpan>[];
  final wordEntries = <WordSpanEntry>[];
  final verseEndEntries = <WordSpanEntry>[];
  var offset = 0;

  if (pageData.pageNumber == 1 || pageData.pageNumber == 2) {
    spans.add(WidgetSpan(child: SizedBox(height: screenSize.height * .175)));
    offset += 1;
  }

  for (var i = 0; i < pageData.verses.length; i++) {
    final verse = pageData.verses[i];
    final nextVerse =
        i + 1 < pageData.verses.length ? pageData.verses[i + 1] : null;
    if (verse.showHeaderAndBasmala) {
      if (theme.showHeader) {
        spans.add(
          WidgetSpan(
            child: HeaderWidget(suraNumber: verse.surah, theme: theme),
          ),
        );
        offset += 1;
      }
      if (theme.showBasmala &&
          pageData.pageNumber != 1 &&
          pageData.pageNumber != 187) {
        const basmalaText = " ﱁ  ﱂﱃﱄ\n";
        spans.add(
          TextSpan(
            text: basmalaText,
            style: TextStyle(
              fontFamily: "QCF_P001",
              package: 'qcf_quran',
              fontSize: getScreenType(context) == ScreenType.large
                  ? theme.basmalaFontSizeLarge * sp
                  : theme.basmalaFontSizeSmall * sp,
              color: theme.basmalaColor,
            ),
          ),
        );
        offset += basmalaText.length;
      }
    }

    var wordIdx = 0;
    final buffer = StringBuffer();
    TextStyle? bufferStyle;
    var hasBufferedText = false;

    void flushBuffer() {
      if (!hasBufferedText) return;
      spans.add(
        TextSpan(
          text: buffer.toString(),
          style: bufferStyle,
        ),
      );
      buffer.clear();
      bufferStyle = null;
      hasBufferedText = false;
    }

    void appendStyledText(String text, TextStyle? style) {
      if (hasBufferedText && bufferStyle == style) {
        buffer.write(text);
        return;
      }
      flushBuffer();
      buffer.write(text);
      bufferStyle = style;
      hasBufferedText = true;
    }

    for (final ch in verse.tokens) {
      if (ch == '\n') {
        appendStyledText('\n', null);
        offset += 1;
        continue;
      }

      final pos = WordPosition(
        surah: verse.surah,
        verse: verse.verse,
        wordIndex: wordIdx,
      );
      final wordStyle = wordHighlightStyle(pos);

      wordEntries.add(
        WordSpanEntry(
          startOffset: offset,
          endOffset: offset + ch.length,
          position: pos,
        ),
      );
      appendStyledText(ch, wordStyle);
      offset += ch.length;
      wordIdx += 1;

      if (verse.isFirstVerseOnPage && wordIdx == 1) {
        final nextPos = WordPosition(
          surah: verse.surah,
          verse: verse.verse,
          wordIndex: 1,
        );
        final hairSpaceStyle =
            wordStyle != null && wordHighlightStyle(nextPos) == wordStyle
                ? wordStyle
                : null;
        appendStyledText('\u200A', hairSpaceStyle);
        offset += 1;
      }
    }
    flushBuffer();

    final verseEndStyle =
        verseEndHighlightStyle(verse.surah, verse.verse, wordIdx);
    final effectiveVerseEndBg =
        theme.verseNumberBackgroundColor ?? verseEndStyle?.backgroundColor;
    final verseEndStart = offset;
    spans.add(
      TextSpan(
        text: verse.verseNumberQcf,
        style: TextStyle(
          fontFamily: pageData.pageFont,
          package: 'qcf_quran',
          color: verseEndStyle?.color ?? theme.verseNumberColor,
          shadows: const [],
          // Inherit the parent line height when highlighted so the background
          // band matches surrounding words without top/bottom white notches.
          height:
              effectiveVerseEndBg != null ? null : theme.verseNumberHeight * h,
          backgroundColor: effectiveVerseEndBg,
          decoration: verseEndStyle?.decoration,
          decorationStyle: verseEndStyle?.decorationStyle,
          decorationColor: verseEndStyle?.decorationColor,
          decorationThickness: verseEndStyle?.decorationThickness,
        ),
      ),
    );
    offset += verse.verseNumberQcf.length;
    verseEndEntries.add(
      WordSpanEntry(
        startOffset: verseEndStart,
        endOffset: offset,
        position: WordPosition(
          surah: verse.surah,
          verse: verse.verse,
          wordIndex: wordIdx > 0 ? wordIdx - 1 : 0,
        ),
      ),
    );

    // qcfData encodes a trailing '\n' after the ayah marker when a Mushaf line
    // ends on that marker. Skip it at page end or right before a surah header
    // (which already renders as a full-width WidgetSpan).
    final nextHasHeader =
        nextVerse != null && nextVerse.showHeaderAndBasmala && theme.showHeader;
    if (verse.hasTrailingNewline && nextVerse != null && !nextHasHeader) {
      spans.add(const TextSpan(text: '\n'));
      offset += 1;
    }
  }

  return (
    spans: spans,
    wordEntries: wordEntries,
    verseEndEntries: verseEndEntries,
  );
}
