import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Merged horizontal underline segment painted beneath one or more adjacent words.
typedef MushafUnderlineSegment = ({Rect rect, Color color, double dotRadius});

/// Paints background highlight rectangles for active word range selection
/// without rebuilding the QCF [TextSpan] tree on every handle move.
class MushafSelectionPainter extends CustomPainter {
  final ValueListenable<List<Rect>> rectsListenable;
  final Color color;

  MushafSelectionPainter({
    required this.rectsListenable,
    required this.color,
  }) : super(repaint: rectsListenable);

  @override
  void paint(Canvas canvas, Size size) {
    final rects = rectsListenable.value;
    if (rects.isEmpty) return;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    for (final rect in rects) {
      canvas.drawRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant MushafSelectionPainter oldDelegate) =>
      oldDelegate.rectsListenable != rectsListenable ||
      oldDelegate.color != color;
}

/// Paints individual rounded pill boxes over each hidden word in Self-Test mode.
class MushafWordMaskPainter extends CustomPainter {
  final ValueListenable<List<Rect>> rectsListenable;
  final Color color;

  MushafWordMaskPainter({
    required this.rectsListenable,
    required this.color,
  }) : super(repaint: rectsListenable);

  @override
  void paint(Canvas canvas, Size size) {
    final rects = rectsListenable.value;
    if (rects.isEmpty) return;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    for (final rect in rects) {
      if (rect.width <= 3 || rect.height <= 4) continue;
      final topInset = rect.height * 0.24;
      final bottomInset = rect.height * 0.20;
      final pill = Rect.fromLTRB(
        rect.left + 1.5,
        rect.top + topInset,
        rect.right - 1.5,
        rect.bottom - bottomInset,
      );
      if (pill.width <= 0 || pill.height <= 0) continue;
      canvas.drawRRect(
        RRect.fromRectAndRadius(pill, const Radius.circular(6)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant MushafWordMaskPainter oldDelegate) =>
      oldDelegate.rectsListenable != rectsListenable ||
      oldDelegate.color != color;
}

/// Paints dotted underlines below word bounding boxes for
/// [ObservationDisplayMode.underline].
class MushafDottedUnderlinePainter extends CustomPainter {
  final ValueListenable<List<MushafUnderlineSegment>> segmentsListenable;

  MushafDottedUnderlinePainter({required this.segmentsListenable})
      : super(repaint: segmentsListenable);

  @override
  void paint(Canvas canvas, Size size) {
    final segments = segmentsListenable.value;
    if (segments.isEmpty) return;

    const dotSpacing = 5.0;
    final paint = Paint()..style = PaintingStyle.fill;

    for (final segment in segments) {
      paint.color = segment.color;
      final dotRadius = segment.dotRadius;
      final y = segment.rect.bottom - 8.0;
      for (var x = segment.rect.left + dotRadius;
          x <= segment.rect.right - dotRadius;
          x += dotSpacing) {
        canvas.drawCircle(Offset(x, y), dotRadius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant MushafDottedUnderlinePainter oldDelegate) =>
      oldDelegate.segmentsListenable != segmentsListenable;
}

/// Paints a temporary fading highlight behind the lines of a navigated-to ayah.
class MushafAyahHighlightPainter extends CustomPainter {
  final ValueListenable<List<RRect>> rectsListenable;
  final Animation<double> opacity;
  final Color color;

  MushafAyahHighlightPainter({
    required this.rectsListenable,
    required this.opacity,
    required this.color,
  }) : super(repaint: Listenable.merge([rectsListenable, opacity]));

  @override
  void paint(Canvas canvas, Size size) {
    final rects = rectsListenable.value;
    final alpha = opacity.value;
    if (rects.isEmpty || alpha <= 0) return;

    final paint = Paint()
      ..color = color.withValues(alpha: color.a * alpha)
      ..style = PaintingStyle.fill;
    for (final rrect in rects) {
      canvas.drawRRect(rrect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant MushafAyahHighlightPainter oldDelegate) =>
      oldDelegate.rectsListenable != rectsListenable ||
      oldDelegate.opacity != opacity ||
      oldDelegate.color != color;
}
