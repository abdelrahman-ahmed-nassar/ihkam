import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../core/quran/word_position.dart';
import 'qcf_page_span_builder.dart';

/// Normalized inclusive word range `[start, end]` for an active drag selection.
class WordSelectionRange {
  final WordPosition anchor;
  final WordPosition focus;

  const WordSelectionRange({required this.anchor, required this.focus});

  const WordSelectionRange.single(WordPosition word)
      : anchor = word,
        focus = word;

  WordPosition get start => anchor <= focus ? anchor : focus;
  WordPosition get end => anchor <= focus ? focus : anchor;

  bool contains(WordPosition pos) => pos >= start && pos <= end;

  WordSelectionRange extendTo(WordPosition word) =>
      WordSelectionRange(anchor: anchor, focus: word);
}

/// Rendered bounding box for a single QCF word glyph on a Mushaf page.
class WordHitBox {
  final WordPosition position;
  final Rect rect;

  const WordHitBox({required this.position, required this.rect});
}

/// Resolves pointer coordinates on a Mushaf [Text.rich] to the corresponding
/// [WordPosition] using cached [RenderParagraph.getBoxesForSelection] bounds.
class MushafWordHitTester {
  static const double _boundsPadding = 12.0;

  List<WordHitBox>? _boxes;
  List<WordHitBox>? _verseEndBoxes;
  Size? _cachedParagraphSize;
  Size? _cachedVerseEndParagraphSize;
  int? _cachedEntryCount;
  int? _cachedVerseEndEntryCount;

  /// Clears cached bounding boxes (call when page, scale, or theme changes).
  void invalidate() {
    _boxes = null;
    _verseEndBoxes = null;
    _cachedParagraphSize = null;
    _cachedVerseEndParagraphSize = null;
    _cachedEntryCount = null;
    _cachedVerseEndEntryCount = null;
  }

  /// Returns cached rendered [WordHitBox] bounds for [entries] in
  /// paragraph-local coordinates.
  List<WordHitBox> getWordBoxes({
    required GlobalKey textKey,
    required List<WordSpanEntry> entries,
  }) {
    final paragraph = _findRenderParagraph(textKey.currentContext);
    if (paragraph == null || entries.isEmpty) return const [];
    return _ensureBoxes(paragraph, entries);
  }

  /// Returns cached rendered [WordHitBox] bounds for verse-end markers in
  /// paragraph-local coordinates.
  List<WordHitBox> getVerseEndBoxes({
    required GlobalKey textKey,
    required List<WordSpanEntry> entries,
  }) {
    final paragraph = _findRenderParagraph(textKey.currentContext);
    if (paragraph == null || entries.isEmpty) return const [];
    return _ensureVerseEndBoxes(paragraph, entries);
  }

  /// Converts a paragraph-local [localRect] into global screen coordinates.
  Rect? localRectToGlobal({
    required GlobalKey textKey,
    required Rect localRect,
  }) {
    final paragraph = _findRenderParagraph(textKey.currentContext);
    if (paragraph == null || !paragraph.attached) return null;
    return Rect.fromPoints(
      paragraph.localToGlobal(localRect.topLeft),
      paragraph.localToGlobal(localRect.bottomRight),
    );
  }

  /// Returns the [WordPosition] under [globalPosition], or `null` if the
  /// pointer is outside the paragraph bounds or no word entries exist.
  WordPosition? hitTest({
    required GlobalKey textKey,
    required List<WordSpanEntry> entries,
    required Offset globalPosition,
  }) {
    final paragraph = _findRenderParagraph(textKey.currentContext);
    if (paragraph == null || entries.isEmpty) return null;

    final localPos = paragraph.globalToLocal(globalPosition);
    if (!paragraph.paintBounds.inflate(_boundsPadding).contains(localPos)) {
      return null;
    }

    final boxes = _ensureBoxes(paragraph, entries);
    if (boxes.isEmpty) return null;

    // Single-pass weighted distance: score == 0 means inside the box, and 4x
    // vertical weight keeps horizontal gaps on the same line.
    WordPosition? nearest;
    var bestScore = double.infinity;
    for (final box in boxes) {
      final dx = _axisDistance(localPos.dx, box.rect.left, box.rect.right);
      final dy = _axisDistance(localPos.dy, box.rect.top, box.rect.bottom) * 4;
      final score = dx * dx + dy * dy;
      if (score == 0) return box.position;
      if (score < bestScore) {
        bestScore = score;
        nearest = box.position;
      }
    }
    return nearest;
  }

  /// Returns the [WordPosition] directly under [globalPosition] (within a tiny
  /// touch cushion around rendered word glyphs), or `null` if the tap landed
  /// on margins, headers, basmala, or empty space.
  WordPosition? hitTestWordExact({
    required GlobalKey textKey,
    required List<WordSpanEntry> entries,
    required Offset globalPosition,
  }) {
    final paragraph = _findRenderParagraph(textKey.currentContext);
    if (paragraph == null || entries.isEmpty) return null;

    final localPos = paragraph.globalToLocal(globalPosition);
    if (!paragraph.paintBounds.contains(localPos)) {
      return null;
    }

    for (final box in _ensureBoxes(paragraph, entries)) {
      if (box.rect.inflate(2.0).contains(localPos)) {
        return box.position;
      }
    }
    return null;
  }

  /// Returns the `(surah, verse)` directly under [globalPosition] when the
  /// tap lands on a verse-end ayah number marker, or `null` if the tap landed
  /// on ayah words, margins, headers, basmala, or empty space.
  ({int surah, int verse})? hitTestAyah({
    required GlobalKey textKey,
    required List<WordSpanEntry> verseEndEntries,
    required Offset globalPosition,
  }) {
    final paragraph = _findRenderParagraph(textKey.currentContext);
    if (paragraph == null || verseEndEntries.isEmpty) return null;

    final localPos = paragraph.globalToLocal(globalPosition);
    if (!paragraph.paintBounds.contains(localPos)) {
      return null;
    }

    for (final box in _ensureVerseEndBoxes(paragraph, verseEndEntries)) {
      if (box.rect.contains(localPos)) {
        return (surah: box.position.surah, verse: box.position.verse);
      }
    }
    return null;
  }

  List<WordHitBox> _ensureBoxes(
    RenderParagraph paragraph,
    List<WordSpanEntry> entries,
  ) {
    final cached = _boxes;
    if (cached != null &&
        _cachedParagraphSize == paragraph.size &&
        _cachedEntryCount == entries.length) {
      return cached;
    }

    final built = _computeBoxes(paragraph, entries);
    _boxes = built;
    _cachedParagraphSize = paragraph.size;
    _cachedEntryCount = entries.length;
    return built;
  }

  List<WordHitBox> _ensureVerseEndBoxes(
    RenderParagraph paragraph,
    List<WordSpanEntry> entries,
  ) {
    final cached = _verseEndBoxes;
    if (cached != null &&
        _cachedVerseEndParagraphSize == paragraph.size &&
        _cachedVerseEndEntryCount == entries.length) {
      return cached;
    }

    final built = _computeBoxes(paragraph, entries);
    _verseEndBoxes = built;
    _cachedVerseEndParagraphSize = paragraph.size;
    _cachedVerseEndEntryCount = entries.length;
    return built;
  }

  static List<WordHitBox> _computeBoxes(
    RenderParagraph paragraph,
    List<WordSpanEntry> entries,
  ) {
    final built = <WordHitBox>[];
    for (final entry in entries) {
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(
          baseOffset: entry.startOffset,
          extentOffset: entry.endOffset,
        ),
      );
      if (boxes.isEmpty) continue;

      var rect = boxes.first.toRect();
      for (var i = 1; i < boxes.length; i++) {
        rect = rect.expandToInclude(boxes[i].toRect());
      }
      built.add(WordHitBox(position: entry.position, rect: rect));
    }
    return built;
  }

  static double _axisDistance(double value, double min, double max) {
    if (value < min) return min - value;
    if (value > max) return value - max;
    return 0.0;
  }

  static RenderParagraph? _findRenderParagraph(BuildContext? context) {
    RenderObject? ro = context?.findRenderObject();
    while (ro != null && ro is! RenderParagraph) {
      RenderObject? child;
      ro.visitChildren((c) => child ??= c);
      ro = child;
    }
    return ro is RenderParagraph ? ro : null;
  }
}
