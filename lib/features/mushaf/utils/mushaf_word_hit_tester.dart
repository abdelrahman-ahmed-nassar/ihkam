import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../memorization/models/memorization_observation.dart';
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
  Size? _cachedParagraphSize;
  int? _cachedEntryCount;

  /// Clears cached bounding boxes (call when page, scale, or theme changes).
  void invalidate() {
    _boxes = null;
    _cachedParagraphSize = null;
    _cachedEntryCount = null;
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

    // 1. Exact hit inside a word's rendered bounding box.
    for (final box in boxes) {
      if (box.rect.contains(localPos)) {
        return box.position;
      }
    }

    // 2. Same-line horizontal match: prevents jumping to an adjacent line when
    //    pressing in a narrow gap between words on the same line.
    WordPosition? sameLineNearest;
    var bestLineDx = double.infinity;
    for (final box in boxes) {
      if (localPos.dy >= box.rect.top && localPos.dy <= box.rect.bottom) {
        final dx = _axisDistance(localPos.dx, box.rect.left, box.rect.right);
        if (dx < bestLineDx) {
          bestLineDx = dx;
          sameLineNearest = box.position;
        }
      }
    }
    if (sameLineNearest != null) return sameLineNearest;

    // 3. Fallback to nearest word bounding box across lines (e.g. line gaps or
    //    verse markers).
    WordPosition? nearest;
    var bestDistSq = double.infinity;
    for (final box in boxes) {
      final dx = _axisDistance(localPos.dx, box.rect.left, box.rect.right);
      final dy = _axisDistance(localPos.dy, box.rect.top, box.rect.bottom);
      final distSq = dx * dx + dy * dy;
      if (distSq < bestDistSq) {
        bestDistSq = distSq;
        nearest = box.position;
      }
    }
    return nearest;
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

    _boxes = built;
    _cachedParagraphSize = paragraph.size;
    _cachedEntryCount = entries.length;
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
