import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/qcf_text_helper.dart';
import '../../../core/quran/quran_metadata.dart';
import '../../../core/theme/app_colors.dart';
import '../../memorization/data/observation_repository.dart';
import '../../memorization/models/memorization_observation.dart';
import '../../memorization/models/observation_display_mode.dart';
import '../../memorization/widgets/mutashabihat_link_sheet.dart';
import '../../memorization/widgets/observation_picker_sheet.dart';
import '../data/gharib_repository.dart';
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
  final bool showGharib;
  final GharibRepository? gharibRepository;
  final bool maskUnrevealedAyahs;
  final Set<int> revealedGlobalAyahs;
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
    this.showGharib = false,
    this.gharibRepository,
    this.maskUnrevealedAyahs = false,
    this.revealedGlobalAyahs = const {},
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
  final ValueNotifier<List<Rect>> _maskNotifier = ValueNotifier(const []);
  final ValueNotifier<List<Rect>> _selectionRectsNotifier =
      ValueNotifier(const []);
  ({
    List<InlineSpan> spans,
    List<WordSpanEntry> wordEntries,
    List<WordSpanEntry> verseEndEntries,
  })? _cachedBuiltSpans;
  Size? _cachedScreenSize;
  AppPalette? _cachedPalette;
  Map<String, List<WordIndexRange>> _gharibGlyphRanges = const {};
  int _gharibLoadToken = 0;

  @override
  void initState() {
    super.initState();
    _pageData = _buildPageData(widget.pageNumber);
    _observationsNotifier = ValueNotifier(widget.observations);
    if (widget.showGharib) {
      _loadGharibForPage();
    }
    _scheduleOverlayUpdate();
  }

  @override
  void dispose() {
    _observationsNotifier.dispose();
    _underlineNotifier.dispose();
    _maskNotifier.dispose();
    _selectionRectsNotifier.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _hitTester.invalidate();
    _cachedBuiltSpans = null;
  }

  @override
  void didUpdateWidget(covariant MushafPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final pageChanged = oldWidget.pageNumber != widget.pageNumber;
    final gharibToggled = oldWidget.showGharib != widget.showGharib;
    final layoutChanged = oldWidget.sp != widget.sp ||
        oldWidget.h != widget.h ||
        oldWidget.theme != widget.theme;
    final observationsChanged =
        !listEquals(oldWidget.observations, widget.observations);
    final revealedChanged = !setEquals(
      oldWidget.revealedGlobalAyahs,
      widget.revealedGlobalAyahs,
    );
    final maskChanged =
        oldWidget.maskUnrevealedAyahs != widget.maskUnrevealedAyahs;
    final displayModeChanged = oldWidget.displayMode != widget.displayMode;

    if (pageChanged) {
      _pageData = _buildPageData(widget.pageNumber);
      _updateSelection(null);
      _hitTester.invalidate();
      _gharibGlyphRanges = const {};
      if (widget.showGharib) {
        _loadGharibForPage();
      } else {
        _gharibLoadToken++;
      }
    } else if (gharibToggled) {
      if (widget.showGharib) {
        _loadGharibForPage();
      } else {
        _gharibLoadToken++;
        _gharibGlyphRanges = const {};
      }
    } else if (layoutChanged) {
      _hitTester.invalidate();
    }

    if (pageChanged ||
        gharibToggled ||
        layoutChanged ||
        observationsChanged ||
        revealedChanged ||
        maskChanged ||
        displayModeChanged) {
      _cachedBuiltSpans = null;
    }

    if (observationsChanged) {
      final updated = widget.observations;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _observationsNotifier.value = updated;
        }
      });
    }
    if (displayModeChanged ||
        gharibToggled ||
        observationsChanged ||
        maskChanged ||
        revealedChanged ||
        pageChanged ||
        layoutChanged) {
      _scheduleOverlayUpdate();
    }
  }

  Future<void> _loadGharibForPage() async {
    final token = ++_gharibLoadToken;
    final repo = widget.gharibRepository ?? GharibRepository.instance;
    if (_pageData.verses.isEmpty) return;

    final resolved = await repo.getGlyphRangesForPage(_pageData);
    if (!mounted || token != _gharibLoadToken) return;
    if (resolved.isEmpty && _gharibGlyphRanges.isEmpty) return;

    setState(() {
      _gharibGlyphRanges = resolved;
      _cachedBuiltSpans = null;
    });
    _scheduleOverlayUpdate();
  }

  bool _isGharibWord(WordPosition pos) {
    if (!widget.showGharib || _gharibGlyphRanges.isEmpty) return false;
    final ranges = _gharibGlyphRanges['${pos.surah}:${pos.verse}'];
    if (ranges == null) return false;
    for (final r in ranges) {
      if (r.contains(pos.wordIndex)) return true;
    }
    return false;
  }

  TextStyle? _styleForGharib() {
    switch (widget.displayMode) {
      case ObservationDisplayMode.off:
      case ObservationDisplayMode.underline:
        return null;
      case ObservationDisplayMode.markers:
        return TextStyle(
          backgroundColor: GharibRepository.swatchColor.withValues(alpha: 0.18),
        );
      case ObservationDisplayMode.textColor:
        return const TextStyle(color: GharibRepository.swatchColor);
    }
  }

  bool _isAyahRevealed(int surah, int verse) {
    if (!widget.maskUnrevealedAyahs) return true;
    return widget.revealedGlobalAyahs.contains(globalAyahId(surah, verse));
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
      case ObservationDisplayMode.textColor:
        return TextStyle(color: obs.type.gradedTextColor(obs.repeatCount));
    }
  }

  void _scheduleOverlayUpdate() {
    final needUnderline = widget.displayMode == ObservationDisplayMode.underline &&
        (widget.observations.isNotEmpty ||
            (widget.showGharib && _gharibGlyphRanges.isNotEmpty));
    final needMask = widget.maskUnrevealedAyahs;

    if (!needUnderline && _underlineNotifier.value.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _underlineNotifier.value = const [];
      });
    }
    if (!needMask && _maskNotifier.value.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _maskNotifier.value = const [];
      });
    }
    if (!needUnderline && !needMask) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final boxes = _hitTester.getWordBoxes(
        textKey: _textKey,
        entries: _wordEntries,
      );
      if (boxes.isEmpty) {
        if (_underlineNotifier.value.isNotEmpty) {
          _underlineNotifier.value = const [];
        }
        if (_maskNotifier.value.isNotEmpty) {
          _maskNotifier.value = const [];
        }
        return;
      }

      if (needMask) {
        final maskRects = <Rect>[
          for (final box in boxes)
            if (!_isAyahRevealed(box.position.surah, box.position.verse))
              box.rect,
        ];
        _maskNotifier.value = maskRects;
      }

      if (!needUnderline) return;
      final segments = <({Rect rect, Color color, double dotRadius})>[];
      for (final box in boxes) {
        if (!_isAyahRevealed(box.position.surah, box.position.verse)) {
          continue;
        }
        MemorizationObservation? matchedObs;
        for (final obs in widget.observations) {
          if (obs.contains(box.position)) {
            matchedObs = obs;
          }
        }
        final Color color;
        final double dotRadius;
        if (matchedObs != null) {
          color = matchedObs.type.gradedUnderlineColor(
            matchedObs.repeatCount,
          );
          dotRadius =
              matchedObs.type.gradedUnderlineWidth(matchedObs.repeatCount) *
                  0.55;
        } else if (_isGharibWord(box.position)) {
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

      _underlineNotifier.value = segments;
    });
  }

  TextStyle? _highlightStyleForWord(WordPosition pos) {
    if (!_isAyahRevealed(pos.surah, pos.verse)) {
      return const TextStyle(color: Colors.transparent);
    }
    if (widget.displayMode == ObservationDisplayMode.off) return null;
    MemorizationObservation? matchedObs;
    for (final obs in widget.observations) {
      if (obs.contains(pos)) {
        matchedObs = obs;
      }
    }
    if (matchedObs != null) return _styleForObservation(matchedObs);
    return _isGharibWord(pos) ? _styleForGharib() : null;
  }

  TextStyle? _highlightStyleForVerseEnd(int surah, int verse, int wordCount) {
    if (wordCount <= 0) return null;
    if (!_isAyahRevealed(surah, verse)) return null;
    final lastWord = WordPosition(
      surah: surah,
      verse: verse,
      wordIndex: wordCount - 1,
    );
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

  void _updateSelection(WordSelectionRange? next) {
    _selection = next;
    if (next == null) {
      if (_selectionRectsNotifier.value.isNotEmpty) {
        _selectionRectsNotifier.value = const [];
      }
      return;
    }
    final boxes = _hitTester.getWordBoxes(
      textKey: _textKey,
      entries: _wordEntries,
    );
    if (boxes.isEmpty) {
      _selectionRectsNotifier.value = const [];
      return;
    }
    _selectionRectsNotifier.value = [
      for (final box in boxes)
        if (next.contains(box.position)) box.rect,
    ];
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
    if (word == null || !_isAyahRevealed(word.surah, word.verse)) return;
    HapticFeedback.selectionClick();
    _updateSelection(WordSelectionRange.single(word));
  }

  void _onLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    final sel = _selection;
    if (sel == null) return;
    final word = _wordAtGlobalPosition(details.globalPosition);
    if (word != null &&
        word != sel.focus &&
        _isAyahRevealed(word.surah, word.verse)) {
      _updateSelection(sel.extendTo(word));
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

    _updateSelection(null);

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
      _updateSelection(null);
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
    if (ayah == null || !_isAyahRevealed(ayah.surah, ayah.verse)) return;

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
    final palette = AppColors.of(context);
    final isPortrait =
        MediaQuery.of(context).orientation == Orientation.portrait;

    if (_cachedBuiltSpans == null ||
        _cachedScreenSize != screenSize ||
        _cachedPalette != palette) {
      _cachedScreenSize = screenSize;
      _cachedPalette = palette;
      _cachedBuiltSpans = buildQcfPageSpans(
        context: context,
        pageData: _pageData,
        theme: widget.theme,
        sp: widget.sp,
        h: widget.h,
        wordHighlightStyle: _highlightStyleForWord,
        verseEndHighlightStyle: _highlightStyleForVerseEnd,
      );
      _wordEntries = _cachedBuiltSpans!.wordEntries;
      _verseEndEntries = _cachedBuiltSpans!.verseEndEntries;
    }
    final built = _cachedBuiltSpans!;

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
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: MushafSelectionPainter(
                    rectsListenable: _selectionRectsNotifier,
                    color: palette.selectionTint,
                  ),
                  child: CustomPaint(
                    painter: MushafWordMaskPainter(
                      rectsListenable: _maskNotifier,
                      color: palette.borderSubtle.withValues(alpha: 0.52),
                    ),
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
          ),
        ),
      ),
    );
  }
}

/// Paints background highlight rectangles for active long-press word drag
/// selection without rebuilding the QCF [TextSpan] tree on every pointer move.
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
