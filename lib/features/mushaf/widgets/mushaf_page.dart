import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/theme/app_colors.dart';
import '../../memorization/data/observation_repository.dart';
import '../../memorization/models/memorization_observation.dart';
import '../../memorization/models/observation_display_mode.dart';
import '../../memorization/widgets/mutashabihat_link_sheet.dart';
import '../../memorization/widgets/observation_picker_sheet.dart';
import '../utils/mushaf_word_hit_tester.dart';
import '../utils/qcf_page_span_builder.dart';
import 'ayah_detail_sheet.dart';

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
  final Future<void> Function(MemorizationObservation observation)?
      onIncrementRepeat;
  final Future<void> Function(
    MemorizationObservation observation,
    bool isMastered,
  )? onSetMastered;
  final MemorizationObservation? Function(
    WordPosition start,
    WordPosition end,
  )? onFindOverlappingObservation;
  final ValueChanged<({int pageNumber, int surah, int verse})>?
      onSelectAyahTarget;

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
    this.onIncrementRepeat,
    this.onSetMastered,
    this.onFindOverlappingObservation,
    this.onSelectAyahTarget,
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
  final ValueNotifier<List<({Rect rect, Color color, double dotRadius})>>
      _underlineNotifier = ValueNotifier(const []);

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
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _hitTester.invalidate();
  }

  @override
  void didUpdateWidget(covariant MushafPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageNumber != widget.pageNumber) {
      _pageData = _buildPageData(widget.pageNumber);
      _selection = null;
      _hitTester.invalidate();
    } else if (oldWidget.sp != widget.sp ||
        oldWidget.h != widget.h ||
        oldWidget.theme != widget.theme) {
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

  TextStyle? _styleForObservation(MemorizationObservation obs) {
    switch (widget.displayMode) {
      case ObservationDisplayMode.off:
      case ObservationDisplayMode.underline:
        return null;
      case ObservationDisplayMode.markers:
        return TextStyle(
          backgroundColor: obs.type.gradedMarkerColor(obs.repeatCount),
        );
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

      final segments = <({Rect rect, Color color, double dotRadius})>[];
      for (final box in boxes) {
        MemorizationObservation? matchedObs;
        for (final obs in widget.observations) {
          if (obs.contains(box.position)) {
            matchedObs = obs;
          }
        }
        if (matchedObs == null) continue;
        final color = matchedObs.type.gradedUnderlineColor(
          matchedObs.repeatCount,
        );
        final dotRadius =
            matchedObs.type.gradedUnderlineWidth(matchedObs.repeatCount) * 0.55;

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

      _underlineNotifier.value = segments;
    });
  }

  TextStyle? _highlightStyleForWord(WordPosition pos) {
    if (_selection?.contains(pos) ?? false) {
      return TextStyle(backgroundColor: AppColors.of(context).selectionTint);
    }
    if (widget.displayMode == ObservationDisplayMode.off) return null;
    MemorizationObservation? matchedObs;
    for (final obs in widget.observations) {
      if (obs.contains(pos)) {
        matchedObs = obs;
      }
    }
    return matchedObs != null ? _styleForObservation(matchedObs) : null;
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
    MemorizationObservation? matchedObs;
    for (final obs in widget.observations) {
      if (obs.contains(lastWord) &&
          (obs.end.surah > surah || obs.end.verse > verse)) {
        matchedObs = obs;
      }
    }
    return matchedObs != null ? _styleForObservation(matchedObs) : null;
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

    final ordered = sel.start <= sel.end
        ? (sel.start, sel.end)
        : (sel.end, sel.start);
    MemorizationObservation? overlapping;
    if (widget.onIncrementRepeat != null) {
      if (widget.onFindOverlappingObservation != null) {
        overlapping = widget.onFindOverlappingObservation!(
          ordered.$1,
          ordered.$2,
        );
      } else {
        for (final obs in widget.observations) {
          if (obs.start <= ordered.$2 && obs.end >= ordered.$1) {
            overlapping = obs;
            break;
          }
        }
      }
    }

    final result = await showObservationPickerSheet(
      context: context,
      pageNumber: widget.pageNumber,
      a: sel.start,
      b: sel.end,
      overlappingObservation: overlapping,
    );
    if (!mounted) return;

    setState(() => _selection = null);

    if (result != null) {
      if (result.repeatExisting && overlapping != null) {
        await widget.onIncrementRepeat?.call(overlapping);
      } else {
        await widget.onCreateObservation(
          sel.start,
          sel.end,
          result.type,
          result.note,
        );
        if (result.type == ObservationType.mutashabihat && mounted) {
          await _openGroupPickerForCreated(sel.start, sel.end);
        }
      }
    }
  }

  Future<void> _openGroupPickerForCreated(
    WordPosition a,
    WordPosition b,
  ) async {
    final ordered = a <= b ? (a, b) : (b, a);
    final pageObs = await ObservationRepository.instance.getObservationsForPage(
      widget.pageNumber,
    );
    if (!mounted) return;
    MemorizationObservation? created;
    for (final obs in pageObs.reversed) {
      if (obs.type == ObservationType.mutashabihat &&
          obs.start == ordered.$1 &&
          obs.end == ordered.$2 &&
          obs.id != null) {
        created = obs;
        break;
      }
    }
    if (created == null) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) {
      await showMutashabihatLinkSheet(context: context, observation: created);
      return;
    }
    final palette = AppColors.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 3),
        dismissDirection: DismissDirection.horizontal,
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.cardBg,
        elevation: 4,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: palette.borderSubtle),
        ),
        content: Directionality(
          textDirection: TextDirection.rtl,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'تم تسجيل موضع المتشابهات',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: ObservationType.mutashabihat.swatchColor,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  messenger.hideCurrentSnackBar();
                  if (!mounted) return;
                  showMutashabihatLinkSheet(
                    context: context,
                    observation: created!,
                  );
                },
                child: const Text(
                  'إضافة لمجموعة',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: Icon(Icons.close, size: 16, color: palette.mutedInk),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                visualDensity: VisualDensity.compact,
                onPressed: () => messenger.hideCurrentSnackBar(),
              ),
            ],
          ),
        ),
      ),
    );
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
      onIncrementRepeat: widget.onIncrementRepeat,
      onSetMastered: widget.onSetMastered,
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
    _scheduleUnderlineUpdate();

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapUp: _onTapUp,
      onLongPressStart: _onLongPressStart,
      onLongPressMoveUpdate: _onLongPressMoveUpdate,
      onLongPressEnd: _onLongPressEnd,
      onLongPressCancel: _onLongPressCancel,
      child: Scrollbar(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: screenSize.height),
            child: SizedBox(
              width: double.infinity,
              child: CustomPaint(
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
                    shadows: [
                      Shadow(
                        color: widget.theme.verseTextColor.withValues(
                          alpha: 0.4,
                        ),
                        offset: const Offset(0.25, 0),
                      ),
                      Shadow(
                        color: widget.theme.verseTextColor.withValues(
                          alpha: 0.4,
                        ),
                        offset: const Offset(0, 0.25),
                      ),
                    ],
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
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints dotted underlines below word bounding boxes for [ObservationDisplayMode.underline].
class MushafDottedUnderlinePainter extends CustomPainter {
  final ValueListenable<List<({Rect rect, Color color, double dotRadius})>>
      segmentsListenable;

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
