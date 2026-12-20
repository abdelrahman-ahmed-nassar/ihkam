import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Manages a [ScrollController] and one-time initial scroll positioning for an
/// index tab so the active item starts in view.
class IndexAutoScrollHelper {
  ScrollController? _controller;
  final GlobalKey activeKey = GlobalKey();
  bool _postFrameScheduled = false;

  /// Returns the [ScrollController], creating it on first layout with an
  /// estimated initial offset from [computeInitialOffset].
  ///
  /// When [shouldAutoScroll] is false (e.g. a search query is active), the
  /// controller starts at `0.0`.
  ScrollController controllerFor({
    required bool shouldAutoScroll,
    required double Function() computeInitialOffset,
  }) {
    if (_controller != null) return _controller!;

    final initialOffset = shouldAutoScroll
        ? math.max(0.0, computeInitialOffset())
        : 0.0;
    _controller = ScrollController(initialScrollOffset: initialOffset);

    if (shouldAutoScroll && !_postFrameScheduled) {
      _postFrameScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = activeKey.currentContext;
        if (ctx != null && ctx.mounted) {
          Scrollable.ensureVisible(
            ctx,
            alignment: 0.3,
            duration: Duration.zero,
          );
        }
      });
    }

    return _controller!;
  }

  void dispose() {
    _controller?.dispose();
  }
}

/// Measures single-line text height using the ambient [DefaultTextStyle] and
/// [MediaQuery.textScalerOf] for accurate initial scroll offset estimates.
double measureIndexTextHeight(
  BuildContext context, {
  required String sampleText,
  required double fontSize,
  FontWeight fontWeight = FontWeight.w500,
  double? height,
}) {
  final style = DefaultTextStyle.of(context).style.copyWith(
    fontSize: fontSize,
    fontWeight: fontWeight,
    height: height,
  );
  final painter = TextPainter(
    text: TextSpan(text: sampleText, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  return painter.height;
}

/// Estimates the scroll offset needed to place [activeIndex] near the upper
/// third of a `ListView.separated` of `IndexPillTile` items.
double estimatePillListInitialOffset(
  BuildContext context, {
  required int activeIndex,
  required double viewportHeight,
  String sampleText = '١. الفاتحة',
}) {
  if (activeIndex <= 0) return 0.0;
  final textHeight = measureIndexTextHeight(
    context,
    sampleText: sampleText,
    fontSize: 16,
  );
  final tileHeight = 28.0 + textHeight;
  final activeTop = 4.0 + activeIndex * (tileHeight + 10.0);
  return activeTop - (viewportHeight - tileHeight) * 0.3;
}
