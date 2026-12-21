import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../core/quran/word_position.dart';
import 'mushaf_overlay_calculator.dart';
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

  List<WordSpanEntry> _wordEntries = const [];
  List<WordSpanEntry> _verseEndEntries = const [];
  List<WordHitBox>? _boxes;
  List<WordHitBox>? _verseEndBoxes;
  Size? _cachedParagraphSize;

  bool get hasEntries =>
      _wordEntries.isNotEmpty || _verseEndEntries.isNotEmpty;

  /// Updates the span entries for the current page and resets cached boxes
  /// when the lists change.
  void setEntries(
    List<WordSpanEntry> wordEntries,
    List<WordSpanEntry> verseEndEntries,
  ) {
    if (identical(_wordEntries, wordEntries) &&
        identical(_verseEndEntries, verseEndEntries)) {
      return;
    }
    _wordEntries = wordEntries;
    _verseEndEntries = verseEndEntries;
    invalidate();
  }

  /// Clears cached bounding boxes (call when scale or layout changes).
  void invalidate() {
    _boxes = null;
    _verseEndBoxes = null;
    _cachedParagraphSize = null;
  }

  /// Clears both entries and cached bounding boxes (call when page content changes).
  void clearEntries() {
    _wordEntries = const [];
    _verseEndEntries = const [];
    invalidate();
  }

  /// Returns cached rendered [WordHitBox] bounds for words in
  /// paragraph-local coordinates.
  List<WordHitBox> getWordBoxes({required GlobalKey textKey}) {
    final paragraph = _findRenderParagraph(textKey.currentContext);
    if (paragraph == null || _wordEntries.isEmpty) return const [];
    _ensureAlignedBoxes(paragraph);
    return _boxes!;
  }

  /// Returns cached rendered [WordHitBox] bounds for verse-end markers in
  /// paragraph-local coordinates.
  List<WordHitBox> getVerseEndBoxes({required GlobalKey textKey}) {
    final paragraph = _findRenderParagraph(textKey.currentContext);
    if (paragraph == null || _verseEndEntries.isEmpty) return const [];
    _ensureAlignedBoxes(paragraph);
    return _verseEndBoxes!;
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
    required Offset globalPosition,
  }) {
    final paragraph = _findRenderParagraph(textKey.currentContext);
    if (paragraph == null || _wordEntries.isEmpty) return null;

    final localPos = paragraph.globalToLocal(globalPosition);
    if (!paragraph.paintBounds.inflate(_boundsPadding).contains(localPos)) {
      return null;
    }

    _ensureAlignedBoxes(paragraph);
    final boxes = _boxes!;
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
    required Offset globalPosition,
  }) {
    final paragraph = _findRenderParagraph(textKey.currentContext);
    if (paragraph == null || _wordEntries.isEmpty) return null;

    final localPos = paragraph.globalToLocal(globalPosition);
    if (!paragraph.paintBounds.contains(localPos)) return null;

    _ensureAlignedBoxes(paragraph);
    for (final box in _boxes!) {
      final trimmed = MushafOverlayCalculator.trimGlyphLineRect(box.rect);
      final hitRect = Rect.fromLTRB(
        trimmed.left - 2.0,
        trimmed.top,
        trimmed.right + 2.0,
        trimmed.bottom,
      );
      if (hitRect.contains(localPos)) return box.position;
    }
    return null;
  }

  /// Returns the `(surah, verse)` directly under [globalPosition] when the
  /// tap lands on a verse-end ayah number marker, or `null` otherwise.
  ({int surah, int verse})? hitTestAyah({
    required GlobalKey textKey,
    required Offset globalPosition,
  }) {
    final paragraph = _findRenderParagraph(textKey.currentContext);
    if (paragraph == null || _verseEndEntries.isEmpty) return null;

    final localPos = paragraph.globalToLocal(globalPosition);
    if (!paragraph.paintBounds.contains(localPos)) return null;

    _ensureAlignedBoxes(paragraph);
    for (final box in _verseEndBoxes!) {
      final trimmed = MushafOverlayCalculator.trimGlyphLineRect(box.rect);
      if (trimmed.contains(localPos)) {
        return (surah: box.position.surah, verse: box.position.verse);
      }
    }
    return null;
  }

  void _ensureAlignedBoxes(RenderParagraph paragraph) {
    if (_boxes != null &&
        _verseEndBoxes != null &&
        _cachedParagraphSize == paragraph.size) {
      return;
    }

    final rawWords = _extractRawBoxes(paragraph, _wordEntries);
    final rawEnds = _extractRawBoxes(paragraph, _verseEndEntries);
    final shifts = _computeLineHorizontalShifts(
      paragraph,
      [...rawWords, ...rawEnds],
    );

    if (shifts.isEmpty) {
      _boxes = rawWords;
      _verseEndBoxes = rawEnds;
    } else {
      final shiftYs = [for (final s in shifts) s.centerY];
      List<WordHitBox> shiftAll(List<WordHitBox> list) => [
            for (final box in list)
              WordHitBox(
                position: box.position,
                rect: () {
                  final dx = shifts[_nearestYIndex(shiftYs, box.rect.center.dy)]
                      .dx;
                  return dx == 0.0
                      ? box.rect
                      : box.rect.shift(Offset(-dx, 0.0));
                }(),
              ),
          ];
      _boxes = shiftAll(rawWords);
      _verseEndBoxes = shiftAll(rawEnds);
    }
    _cachedParagraphSize = paragraph.size;
  }

  static List<WordHitBox> _extractRawBoxes(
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

  /// Compensates for an Android `SkParagraph` quirk where
  /// `getBoxesForSelection` shifts `TextDirection.rtl` lines ending in `\n`
  /// rightward relative to their true `LineMetrics.left` painted position.
  static List<({double centerY, double dx})> _computeLineHorizontalShifts(
    RenderParagraph paragraph,
    List<WordHitBox> allGlyphBoxes,
  ) {
    if (allGlyphBoxes.isEmpty) return const [];

    final placeholderDims = <PlaceholderDimensions>[];
    paragraph.visitChildren((child) {
      if (child is RenderBox && child.hasSize) {
        placeholderDims.add(
          PlaceholderDimensions(
            size: child.size,
            alignment: PlaceholderAlignment.bottom,
          ),
        );
      }
    });

    final tp = TextPainter(
      text: paragraph.text,
      textAlign: paragraph.textAlign,
      textDirection: paragraph.textDirection,
      locale: paragraph.locale,
      textScaler: paragraph.textScaler,
      strutStyle: paragraph.strutStyle,
    );
    if (placeholderDims.isNotEmpty) {
      tp.setPlaceholderDimensions(placeholderDims);
    }
    tp.layout(minWidth: paragraph.size.width, maxWidth: paragraph.size.width);

    try {
      final lines = tp.computeLineMetrics();
      if (lines.isEmpty) return const [];

      final lineCenters = [
        for (final l in lines) l.baseline - l.ascent + l.height * 0.5,
      ];
      final minLefts = List<double>.filled(lines.length, double.infinity);
      final maxRights = List<double>.filled(
        lines.length,
        double.negativeInfinity,
      );

      for (final box in allGlyphBoxes) {
        if (box.rect.right <= box.rect.left) continue;
        final i = _nearestYIndex(lineCenters, box.rect.center.dy);
        if (box.rect.left < minLefts[i]) minLefts[i] = box.rect.left;
        if (box.rect.right > maxRights[i]) maxRights[i] = box.rect.right;
      }

      var hasShift = false;
      final shifts = <({double centerY, double dx})>[];
      for (var i = 0; i < lines.length; i++) {
        if (!minLefts[i].isFinite || lines[i].width <= 0) continue;
        final lineCenterX = lines[i].left + lines[i].width * 0.5;
        final boxCenterX = (minLefts[i] + maxRights[i]) * 0.5;
        final dx = boxCenterX - lineCenterX;
        final effectiveDx = dx.abs() > 0.5 ? dx : 0.0;
        if (effectiveDx != 0.0) hasShift = true;
        shifts.add((centerY: lineCenters[i], dx: effectiveDx));
      }
      return hasShift ? shifts : const [];
    } finally {
      tp.dispose();
    }
  }

  static int _nearestYIndex(List<double> ys, double y) {
    var bestIdx = 0;
    var bestDist = (y - ys[0]).abs();
    for (var i = 1; i < ys.length; i++) {
      final dist = (y - ys[i]).abs();
      if (dist < bestDist) {
        bestDist = dist;
        bestIdx = i;
      }
    }
    return bestIdx;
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
