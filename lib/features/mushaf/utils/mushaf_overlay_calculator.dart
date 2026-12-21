import 'package:flutter/material.dart';

import '../../../core/quran/qcf_text_helper.dart';
import '../../memorization/models/memorization_observation.dart';
import '../data/gharib_repository.dart';
import '../widgets/mushaf_painters.dart';
import 'mushaf_word_hit_tester.dart';

/// Pure geometry and observation-matching helpers for [MushafPage] overlays.
abstract final class MushafOverlayCalculator {
  /// Trims the oversized vertical ascent/descent padding baked into QCF font
  /// metrics so selection boxes, handle stems, and exact tap targets hug the
  /// visible glyph line rather than colliding with adjacent lines.
  static Rect trimGlyphLineRect(
    Rect rect, {
    double topFraction = 0.16,
    double bottomFraction = 0.18,
  }) {
    if (rect.height <= 4.0) return rect;
    final top = rect.top + rect.height * topFraction;
    final bottom = rect.bottom - rect.height * bottomFraction;
    if (bottom <= top) return rect;
    return Rect.fromLTRB(rect.left, top, rect.right, bottom);
  }

  /// Returns the latest observation in [observations] containing [pos], or `null`.
  static MemorizationObservation? matchObservationAt(
    List<MemorizationObservation> observations,
    WordPosition pos,
  ) {
    MemorizationObservation? matched;
    for (final obs in observations) {
      if (obs.contains(pos)) {
        matched = obs;
      }
    }
    return matched;
  }

  /// Returns `true` if [pos] belongs to any resolved Gharib range in [gharibRanges].
  static bool isGharibWord(
    Map<String, List<WordIndexRange>> gharibRanges,
    WordPosition pos,
  ) {
    if (gharibRanges.isEmpty) return false;
    final ranges = gharibRanges['${pos.surah}:${pos.verse}'];
    if (ranges == null) return false;
    for (final r in ranges) {
      if (r.contains(pos.wordIndex)) return true;
    }
    return false;
  }

  /// Computes bounding rects for all words belonging to unrevealed ayahs.
  static List<Rect> computeMaskRects({
    required List<WordHitBox> boxes,
    required bool Function(int surah, int verse) isAyahRevealed,
  }) {
    return [
      for (final box in boxes)
        if (!isAyahRevealed(box.position.surah, box.position.verse)) box.rect,
    ];
  }

  /// Computes merged horizontal dotted-underline segments for visible
  /// observations and Gharib words.
  static List<MushafUnderlineSegment> computeUnderlineSegments({
    required List<WordHitBox> boxes,
    required List<MemorizationObservation> observations,
    required bool showGharib,
    required Map<String, List<WordIndexRange>> gharibGlyphRanges,
    required bool Function(int surah, int verse) isAyahRevealed,
  }) {
    final segments = <MushafUnderlineSegment>[];
    for (final box in boxes) {
      if (!isAyahRevealed(box.position.surah, box.position.verse)) {
        continue;
      }
      final matchedObs = matchObservationAt(observations, box.position);
      final Color color;
      final double dotRadius;
      if (matchedObs != null) {
        color = matchedObs.type.gradedUnderlineColor(matchedObs.repeatCount);
        dotRadius =
            matchedObs.type.gradedUnderlineWidth(matchedObs.repeatCount) * 0.55;
      } else if (showGharib && isGharibWord(gharibGlyphRanges, box.position)) {
        color = GharibRepository.swatchColor;
        dotRadius = 2.0 * 0.55;
      } else {
        continue;
      }

      if (segments.isNotEmpty) {
        final prev = segments.last;
        final sameLine = (prev.rect.bottom - box.rect.bottom).abs() < 4.0;
        final horizontalGap = box.rect.left > prev.rect.right
            ? box.rect.left - prev.rect.right
            : prev.rect.left > box.rect.right
                ? prev.rect.left - box.rect.right
                : 0.0;
        if (prev.color == color &&
            prev.dotRadius == dotRadius &&
            sameLine &&
            horizontalGap < 16.0) {
          segments[segments.length - 1] = (
            rect: prev.rect.expandToInclude(box.rect),
            color: color,
            dotRadius: dotRadius,
          );
          continue;
        }
      }
      segments.add((rect: box.rect, color: color, dotRadius: dotRadius));
    }
    return segments;
  }

  /// Computes merged per-line rounded highlight boxes for all words and the
  /// verse-end marker belonging to `(surah, verse)`.
  static List<RRect> computeAyahHighlightRRects({
    required List<WordHitBox> wordBoxes,
    required List<WordHitBox> verseEndBoxes,
    required int surah,
    required int verse,
  }) {
    final ayahBoxes = <Rect>[
      for (final b in wordBoxes)
        if (b.position.surah == surah && b.position.verse == verse) b.rect,
      for (final b in verseEndBoxes)
        if (b.position.surah == surah && b.position.verse == verse) b.rect,
    ];
    if (ayahBoxes.isEmpty) return const [];

    ayahBoxes.sort((a, b) {
      final dy = a.center.dy - b.center.dy;
      if (dy.abs() > 8.0) return dy.compareTo(0);
      return a.left.compareTo(b.left);
    });

    final lineRects = <Rect>[];
    for (final rect in ayahBoxes) {
      if (lineRects.isNotEmpty) {
        final prev = lineRects.last;
        final sameLine = (prev.center.dy - rect.center.dy).abs() <
            (prev.height * 0.5).clamp(6.0, 24.0);
        if (sameLine) {
          lineRects[lineRects.length - 1] = prev.expandToInclude(rect);
          continue;
        }
      }
      lineRects.add(rect);
    }

    return [
      for (final r in lineRects)
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            r.left - 3.0,
            r.top + r.height * 0.10,
            r.right + 3.0,
            r.bottom - r.height * 0.06,
          ),
          const Radius.circular(6),
        ),
    ];
  }
}
