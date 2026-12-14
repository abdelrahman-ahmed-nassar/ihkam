import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/quran_metadata.dart';
import '../../../core/theme/app_colors.dart';
import '../../memorization/models/memorization_observation.dart';
import '../../memorization/models/observation_display_mode.dart';
import '../../memorization/widgets/observation_picker_sheet.dart';
import '../utils/mushaf_word_hit_tester.dart';
import '../utils/qcf_page_span_builder.dart';
import 'ayah_detail_sheet.dart';
import 'rub_checkpoint_badge.dart';

/// Renders a single Mushaf page with per-word QCF spans, supporting
/// long-press-and-drag word range selection and tapping an ayah to open its
/// detail sheet.
class MushafPage extends StatefulWidget {
  final int pageNumber;
  final QcfThemeData theme;
  final double sp;
  final double h;
  final List<MemorizationObservation> observations;
  final ObservationDisplayMode displayMode;
  final Future<void> Function(
    WordPosition start,
    WordPosition end,
    ObservationType type,
    String? note,
  ) onCreateObservation;
  final Future<void> Function(
    MemorizationObservation observation,
    ObservationType type,
    String? note,
  ) onUpdateObservation;
  final Future<void> Function(MemorizationObservation observation)
      onDeleteObservation;
  final ValueChanged<({int pageNumber, int surah, int verse})>?
      onSelectAyahTarget;
  final double swipeGutterHalf;

  const MushafPage({
    super.key,
    required this.pageNumber,
    this.theme = const QcfThemeData(),
    this.sp = 1.0,
    this.h = 1.0,
    this.observations = const [],
    this.displayMode = ObservationDisplayMode.markers,
    required this.onCreateObservation,
    required this.onUpdateObservation,
    required this.onDeleteObservation,
    this.onSelectAyahTarget,
    this.swipeGutterHalf = 0.0,
  });

  @override
  State<MushafPage> createState() => _MushafPageState();
}

class _MushafPageState extends State<MushafPage> {
  final GlobalKey _textKey = GlobalKey();
  final MushafWordHitTester _hitTester = MushafWordHitTester();
  late QcfPageData _pageData;
  List<WordSpanEntry> _wordEntries = const [];
  List<WordSpanEntry> _verseEndEntries = const [];
  WordSelectionRange? _selection;
  late final ValueNotifier<List<MemorizationObservation>> _observationsNotifier;
  final ValueNotifier<List<({Rect rect, Color color})>> _underlineNotifier =
      ValueNotifier(const []);
  final ValueNotifier<double?> _rubBadgeCenterY = ValueNotifier(null);
  bool _rubBadgeDirty = true;

  @override
  void initState() {
    super.initState();
    _pageData = _buildPageData(widget.pageNumber);
    _observationsNotifier = ValueNotifier(widget.observations);
  }

  @override
  void dispose() {
    _observationsNotifier.dispose();
    _underlineNotifier.dispose();
    _rubBadgeCenterY.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _hitTester.invalidate();
    _rubBadgeDirty = true;
  }

  @override
  void didUpdateWidget(covariant MushafPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageNumber != widget.pageNumber) {
      _pageData = _buildPageData(widget.pageNumber);
      _selection = null;
      _rubBadgeCenterY.value = null;
      _rubBadgeDirty = true;
      _hitTester.invalidate();
    } else if (oldWidget.sp != widget.sp ||
        oldWidget.h != widget.h ||
        oldWidget.theme != widget.theme ||
        oldWidget.swipeGutterHalf != widget.swipeGutterHalf) {
      _rubBadgeDirty = true;
      _hitTester.invalidate();
    }
    if (oldWidget.observations != widget.observations) {
      final updated = widget.observations;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _observationsNotifier.value = updated;
        }
      });
    }
  }

  QcfPageData _buildPageData(int pageNumber) {
    if (pageNumber < 1 || pageNumber > totalPagesCount) {
      return QcfPageData(
        pageNumber: pageNumber,
        pageFont: '',
        verses: const [],
      );
    }
    return QcfPageData.forPage(pageNumber);
  }

  TextStyle? _styleForObservationType(ObservationType type) {
    switch (widget.displayMode) {
      case ObservationDisplayMode.off:
      case ObservationDisplayMode.underline:
        return null;
      case ObservationDisplayMode.markers:
        return TextStyle(backgroundColor: type.markerColor);
    }
  }

  void _scheduleUnderlineUpdate() {
    if (widget.displayMode != ObservationDisplayMode.underline ||
        widget.observations.isEmpty) {
      if (_underlineNotifier.value.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _underlineNotifier.value = const [];
        });
      }
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          widget.displayMode != ObservationDisplayMode.underline ||
          widget.observations.isEmpty) {
        return;
      }
      final boxes = _hitTester.getWordBoxes(
        textKey: _textKey,
        entries: _wordEntries,
      );
      if (boxes.isEmpty) {
        _underlineNotifier.value = const [];
        return;
      }

      final segments = <({Rect rect, Color color})>[];
      for (final box in boxes) {
        ObservationType? matchedType;
        for (final obs in widget.observations) {
          if (obs.contains(box.position)) {
            matchedType = obs.type;
          }
        }
        if (matchedType == null) continue;
        final color = matchedType.swatchColor;

        if (segments.isNotEmpty) {
          final prev = segments.last;
          final sameLine = (prev.rect.bottom - box.rect.bottom).abs() < 4.0;
          final horizontalGap = box.rect.left > prev.rect.right
              ? box.rect.left - prev.rect.right
              : prev.rect.left > box.rect.right
                  ? prev.rect.left - box.rect.right
                  : 0.0;
          if (prev.color == color && sameLine && horizontalGap < 16.0) {
            segments[segments.length - 1] = (
              rect: prev.rect.expandToInclude(box.rect),
              color: color,
            );
            continue;
          }
        }
        segments.add((rect: box.rect, color: color));
      }

      _underlineNotifier.value = segments;
    });
  }

  void _scheduleRubBadgeUpdate(PageMeta meta) {
    if (!_rubBadgeDirty) return;
    _rubBadgeDirty = false;

    final rubId = meta.startingRubId;
    final rubGlobalAyah = meta.startingRubGlobalAyah;
    if (rubId == null || rubGlobalAyah == null || widget.swipeGutterHalf <= 0) {
      if (_rubBadgeCenterY.value != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _rubBadgeCenterY.value = null;
        });
      }
      return;
    }

    final target = ayahFromGlobalId(rubGlobalAyah);
    WordSpanEntry? firstWord;
    for (final entry in _wordEntries) {
      if (entry.position.surah == target.surah &&
          entry.position.verse == target.verse) {
        firstWord = entry;
        break;
      }
    }
    if (firstWord == null) return;
    final entry = firstWord;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final boxes = _hitTester.getWordBoxes(
        textKey: _textKey,
        entries: [entry],
      );
      final centerY = boxes.isNotEmpty ? boxes.first.rect.center.dy : null;
      if (_rubBadgeCenterY.value != centerY) {
        _rubBadgeCenterY.value = centerY;
      }
    });
  }

  TextStyle? _highlightStyleForWord(WordPosition pos) {
    if (_selection?.contains(pos) ?? false) {
      return TextStyle(backgroundColor: AppColors.of(context).selectionTint);
    }
    if (widget.displayMode == ObservationDisplayMode.off) return null;
    ObservationType? matchedType;
    for (final obs in widget.observations) {
      if (obs.contains(pos)) {
        matchedType = obs.type;
      }
    }
    return matchedType != null ? _styleForObservationType(matchedType) : null;
  }

  TextStyle? _highlightStyleForVerseEnd(int surah, int verse, int wordCount) {
    if (wordCount <= 0) return null;
    final lastWord = WordPosition(
      surah: surah,
      verse: verse,
      wordIndex: wordCount - 1,
    );
    final sel = _selection;
    if (sel != null &&
        sel.contains(lastWord) &&
        (sel.end.surah > surah || sel.end.verse > verse)) {
      return TextStyle(backgroundColor: AppColors.of(context).selectionTint);
    }
    if (widget.displayMode == ObservationDisplayMode.off) return null;
    ObservationType? matchedType;
    for (final obs in widget.observations) {
      if (obs.contains(lastWord) &&
          (obs.end.surah > surah || obs.end.verse > verse)) {
        matchedType = obs.type;
      }
    }
    return matchedType != null ? _styleForObservationType(matchedType) : null;
  }

  WordPosition? _wordAtGlobalPosition(Offset globalPos) {
    return _hitTester.hitTest(
      textKey: _textKey,
      entries: _wordEntries,
      globalPosition: globalPos,
    );
  }

  void _onLongPressStart(LongPressStartDetails details) {
    final word = _wordAtGlobalPosition(details.globalPosition);
    if (word == null) return;
    HapticFeedback.selectionClick();
    setState(() => _selection = WordSelectionRange.single(word));
  }

  void _onLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    final sel = _selection;
    if (sel == null) return;
    final word = _wordAtGlobalPosition(details.globalPosition);
    if (word != null && word != sel.focus) {
      setState(() => _selection = sel.extendTo(word));
    }
  }

  Future<void> _onLongPressEnd(LongPressEndDetails details) async {
    final sel = _selection;
    if (sel == null) return;

    final result = await showObservationPickerSheet(
      context: context,
      pageNumber: widget.pageNumber,
      a: sel.start,
      b: sel.end,
    );
    if (!mounted) return;

    setState(() => _selection = null);

    if (result != null) {
      await widget.onCreateObservation(
        sel.start,
        sel.end,
        result.type,
        result.note,
      );
    }
  }

  void _onLongPressCancel() {
    if (_selection != null) {
      setState(() => _selection = null);
    }
  }

  Future<void> _onTapUp(TapUpDetails details) async {
    if (_selection != null) return;
    final ayah = _hitTester.hitTestAyah(
      textKey: _textKey,
      wordEntries: _wordEntries,
      verseEndEntries: _verseEndEntries,
      globalPosition: details.globalPosition,
    );
    if (ayah == null) return;

    final target = await showAyahDetailSheet(
      context: context,
      pageNumber: widget.pageNumber,
      surah: ayah.surah,
      verse: ayah.verse,
      observationsListenable: _observationsNotifier,
      onUpdateObservation: widget.onUpdateObservation,
      onDeleteObservation: widget.onDeleteObservation,
    );
    if (target != null) {
      widget.onSelectAyahTarget?.call(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.pageNumber < 1 || widget.pageNumber > totalPagesCount) {
      return Center(child: Text('Invalid page number: ${widget.pageNumber}'));
    }

    final baseFontSize = getFontSize(widget.pageNumber, context) * widget.sp;
    final screenSize = MediaQuery.of(context).size;
    final isPortrait =
        MediaQuery.of(context).orientation == Orientation.portrait;

    final built = buildQcfPageSpans(
      context: context,
      pageData: _pageData,
      theme: widget.theme,
      sp: widget.sp,
      h: widget.h,
      wordHighlightStyle: _highlightStyleForWord,
      verseEndHighlightStyle: _highlightStyleForVerseEnd,
    );
    _wordEntries = built.wordEntries;
    _verseEndEntries = built.verseEndEntries;
    final meta = pageMeta(widget.pageNumber);
    _scheduleUnderlineUpdate();
    _scheduleRubBadgeUpdate(meta);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapUp: _onTapUp,
      onLongPressStart: _onLongPressStart,
      onLongPressMoveUpdate: _onLongPressMoveUpdate,
      onLongPressEnd: _onLongPressEnd,
      onLongPressCancel: _onLongPressCancel,
      child: Scrollbar(
        child: SingleChildScrollView(
          clipBehavior: Clip.none,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: screenSize.height),
            child: SizedBox(
              width: double.infinity,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  CustomPaint(
                    painter: MushafDottedUnderlinePainter(
                      segmentsListenable: _underlineNotifier,
                    ),
                    child: Text.rich(
                      TextSpan(children: built.spans),
                      key: _textKey,
                      locale: const Locale("ar"),
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontFamily: _pageData.pageFont,
                        package: 'qcf_quran',
                        fontSize: isPortrait
                            ? baseFontSize
                            : (widget.pageNumber == 1 || widget.pageNumber == 2)
                                ? 20 * widget.sp
                                : baseFontSize - (17 * widget.sp),
                        color: widget.theme.verseTextColor,
                        height: isPortrait
                            ? (widget.pageNumber == 1 || widget.pageNumber == 2)
                                ? 2.2 * widget.h
                                : widget.theme.verseHeight * widget.h
                            : 4 * widget.h,
                        letterSpacing: widget.theme.letterSpacing,
                        wordSpacing: widget.theme.wordSpacing,
                      ),
                    ),
                  ),
                  if (meta.startingRubId != null && widget.swipeGutterHalf > 0)
                    ValueListenableBuilder<double?>(
                      valueListenable: _rubBadgeCenterY,
                      builder: (context, centerY, _) {
                        if (centerY == null) return const SizedBox.shrink();
                        final top = (centerY - RubCheckpointBadge.badgeHeight / 2)
                            .clamp(0.0, double.infinity);
                        return Positioned(
                          top: top,
                          right: -(widget.swipeGutterHalf +
                              RubCheckpointBadge.badgeWidth / 2),
                          child: IgnorePointer(
                            child: RubCheckpointBadge(
                              rubId: meta.startingRubId!,
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints dotted underlines below word bounding boxes for [ObservationDisplayMode.underline].
class MushafDottedUnderlinePainter extends CustomPainter {
  final ValueListenable<List<({Rect rect, Color color})>> segmentsListenable;

  MushafDottedUnderlinePainter({required this.segmentsListenable})
      : super(repaint: segmentsListenable);

  @override
  void paint(Canvas canvas, Size size) {
    final segments = segmentsListenable.value;
    if (segments.isEmpty) return;

    const dotRadius = 1.25;
    const dotSpacing = 5.0;
    final paint = Paint()..style = PaintingStyle.fill;

    for (final segment in segments) {
      paint.color = segment.color;
      final y = segment.rect.bottom - 5.0;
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
