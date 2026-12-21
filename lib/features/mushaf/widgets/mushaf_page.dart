import 'dart:math' as math;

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
import '../../memorization/widgets/observation_action_sheet.dart';
import '../../memorization/widgets/observation_picker_sheet.dart';
import '../data/gharib_repository.dart';
import '../data/topics_repository.dart';
import '../models/word_selection_mode.dart';
import '../utils/mushaf_overlay_calculator.dart';
import '../utils/mushaf_word_hit_tester.dart';
import '../utils/qcf_page_span_builder.dart';
import 'ayah_detail_sheet.dart';
import 'mushaf_painters.dart';
import 'mushaf_selection_overlay.dart';

export 'mushaf_painters.dart';

/// Renders a single Mushaf page with per-word QCF spans, supporting
/// tap-to-select word range handles with a floating callout menu and tapping
/// an ayah number to open its detail sheet.
class MushafPage extends StatefulWidget {
  final int pageNumber;
  final QcfThemeData theme;
  final double sp;
  final double h;
  final double horizontalPadding;
  final List<MemorizationObservation> observations;
  final ObservationDisplayMode displayMode;
  final bool showGharib;
  final GharibRepository? gharibRepository;
  final bool showTopics;
  final TopicsRepository? topicsRepository;
  final bool maskUnrevealedAyahs;
  final Set<int> revealedGlobalAyahs;
  final Future<MemorizationObservation?> Function(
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
  final ValueListenable<({int pageNumber, int surah, int verse, int token})?>?
      highlightedAyahListenable;
  final ValueChanged<int>? onAyahHighlightCompleted;
  final ValueChanged<bool>? onSelectionActiveChanged;
  final WordSelectionMode selectionMode;

  const MushafPage({
    super.key,
    required this.pageNumber,
    this.theme = const QcfThemeData(),
    this.sp = 1.0,
    this.h = 1.0,
    this.horizontalPadding = 0.0,
    this.observations = const [],
    this.displayMode = ObservationDisplayMode.textColor,
    this.showGharib = false,
    this.gharibRepository,
    this.showTopics = false,
    this.topicsRepository,
    this.maskUnrevealedAyahs = false,
    this.revealedGlobalAyahs = const {},
    required this.onCreateObservation,
    required this.onUpdateObservation,
    required this.onDeleteObservation,
    this.onIncrementRepeat,
    this.onSetMastered,
    this.onFindOverlappingObservation,
    this.onSelectAyahTarget,
    this.highlightedAyahListenable,
    this.onAyahHighlightCompleted,
    this.onSelectionActiveChanged,
    this.selectionMode = WordSelectionMode.tapHandles,
  });

  @override
  State<MushafPage> createState() => MushafPageState();
}

/// State for [MushafPage], also exposing live word/ayah-number screen bounds
/// for the interactive product tour.
class MushafPageState extends State<MushafPage>
    with SingleTickerProviderStateMixin {
  final GlobalKey _textKey = GlobalKey();
  final ScrollController _verticalScrollController = ScrollController();
  final MushafWordHitTester _hitTester = MushafWordHitTester();
  late QcfPageData _pageData;
  WordSelectionRange? _selection;
  ({Rect startRect, Rect endRect, Rect unionBounds})? _selectionLayout;
  WordPosition? _dragAnchor;
  bool _isDraggingHandle = false;
  ValueNotifier<List<MemorizationObservation>>? _observationsNotifier;
  ValueNotifier<List<MushafUnderlineSegment>>? _underlineNotifier;
  ValueNotifier<List<Rect>>? _maskNotifier;
  ValueNotifier<List<Rect>>? _selectionRectsNotifier;
  ValueNotifier<List<RRect>>? _ayahHighlightRectsNotifier;
  AnimationController? _ayahHighlightController;
  Animation<double>? _ayahHighlightOpacity;
  int? _activeHighlightToken;
  int? _lastCompletedHighlightToken;
  List<InlineSpan>? _cachedBuiltSpans;
  Size? _cachedScreenSize;
  AppPalette? _cachedPalette;
  double? _cachedRawFontSize;
  double? _cachedFitWidth;
  TextScaler? _cachedTextScaler;
  double? _cachedFittedFontSize;
  Map<String, List<WordIndexRange>> _gharibGlyphRanges = const {};
  int _gharibLoadToken = 0;
  int _topicsLoadToken = 0;

  @override
  void initState() {
    super.initState();
    _pageData = _buildPageData(widget.pageNumber);
    PaintingBinding.instance.systemFonts.addListener(_onSystemFontsChanged);
    widget.highlightedAyahListenable?.addListener(_onHighlightListenableChanged);
    if (widget.showGharib) {
      _loadGharibForPage();
    }
    if (widget.showTopics) {
      _ensureTopicsLoaded();
    }
    _scheduleOverlayUpdate();
    _syncHighlightFromListenable();
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_onSystemFontsChanged);
    widget.highlightedAyahListenable
        ?.removeListener(_onHighlightListenableChanged);
    if (_selection != null) {
      final notify = widget.onSelectionActiveChanged;
      if (notify != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => notify(false));
      }
    }
    _ayahHighlightController?.dispose();
    _ayahHighlightRectsNotifier?.dispose();
    _verticalScrollController.dispose();
    _observationsNotifier?.dispose();
    _underlineNotifier?.dispose();
    _maskNotifier?.dispose();
    _selectionRectsNotifier?.dispose();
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
    if (oldWidget.highlightedAyahListenable !=
        widget.highlightedAyahListenable) {
      oldWidget.highlightedAyahListenable
          ?.removeListener(_onHighlightListenableChanged);
      widget.highlightedAyahListenable
          ?.addListener(_onHighlightListenableChanged);
    }

    final pageChanged = oldWidget.pageNumber != widget.pageNumber;
    final headerConfigChanged =
        oldWidget.theme.showHeader != widget.theme.showHeader ||
            oldWidget.theme.showBasmala != widget.theme.showBasmala;
    final gharibToggled = oldWidget.showGharib != widget.showGharib;
    final topicsToggled = oldWidget.showTopics != widget.showTopics ||
        oldWidget.topicsRepository != widget.topicsRepository;
    final layoutChanged = oldWidget.sp != widget.sp ||
        oldWidget.h != widget.h ||
        oldWidget.horizontalPadding != widget.horizontalPadding ||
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
      _invalidateFittedFontSize();
      _updateSelection(null, notifyBuildSafe: true);
      _clearAyahHighlight();
      _hitTester.clearEntries();
      _gharibGlyphRanges = const {};
      if (widget.showGharib) {
        _loadGharibForPage();
      } else {
        _gharibLoadToken++;
      }
    } else if (headerConfigChanged) {
      _hitTester.clearEntries();
    } else if (gharibToggled) {
      if (widget.showGharib) {
        _loadGharibForPage();
      } else {
        _gharibLoadToken++;
        _gharibGlyphRanges = const {};
      }
    } else if (layoutChanged) {
      _invalidateFittedFontSize();
      _hitTester.invalidate();
      if (_selection != null) {
        _updateSelection(null, notifyBuildSafe: true);
      }
    } else if (oldWidget.selectionMode != widget.selectionMode &&
        _selection != null) {
      _updateSelection(null, notifyBuildSafe: true);
    }

    if (topicsToggled && widget.showTopics) {
      _ensureTopicsLoaded();
    }

    if (pageChanged ||
        gharibToggled ||
        topicsToggled ||
        layoutChanged ||
        observationsChanged ||
        revealedChanged ||
        maskChanged ||
        displayModeChanged) {
      _cachedBuiltSpans = null;
    }

    if (observationsChanged && _observationsNotifier != null) {
      final updated = widget.observations;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _observationsNotifier?.value = updated;
        }
      });
    }
    if (displayModeChanged ||
        gharibToggled ||
        topicsToggled ||
        observationsChanged ||
        maskChanged ||
        revealedChanged ||
        pageChanged ||
        layoutChanged) {
      _scheduleOverlayUpdate();
    }

    if (pageChanged ||
        oldWidget.highlightedAyahListenable !=
            widget.highlightedAyahListenable) {
      _syncHighlightFromListenable();
    }
  }

  void _ensureHitTesterEntries() {
    if (_hitTester.hasEntries) return;
    final entries = buildQcfHitTestEntries(
      pageData: _pageData,
      theme: widget.theme,
    );
    _hitTester.setEntries(entries.wordEntries, entries.verseEndEntries);
  }

  ValueNotifier<List<MushafUnderlineSegment>> _ensureUnderlineNotifier() =>
      _underlineNotifier ??= ValueNotifier(const []);

  ValueNotifier<List<Rect>> _ensureMaskNotifier() =>
      _maskNotifier ??= ValueNotifier(const []);

  ValueNotifier<List<Rect>> _ensureSelectionRectsNotifier() =>
      _selectionRectsNotifier ??= ValueNotifier(const []);

  void _ensureHighlightController() {
    if (_ayahHighlightController != null) return;
    _ayahHighlightRectsNotifier = ValueNotifier(const []);
    final controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
    _ayahHighlightOpacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 10,
      ),
      TweenSequenceItem(
        tween: ConstantTween(1.0),
        weight: 55,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 35,
      ),
    ]).animate(controller);
    controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        final finishedToken = _activeHighlightToken;
        _ayahHighlightRectsNotifier?.value = const [];
        _activeHighlightToken = null;
        _lastCompletedHighlightToken = finishedToken;
        if (finishedToken != null) {
          widget.onAyahHighlightCompleted?.call(finishedToken);
        }
      }
    });
    _ayahHighlightController = controller;
  }

  void _onHighlightListenableChanged() {
    if (!mounted) return;
    _syncHighlightFromListenable();
  }

  void _syncHighlightFromListenable() {
    final target = widget.highlightedAyahListenable?.value;
    if (target != null && target.pageNumber == widget.pageNumber) {
      if (target.token != _activeHighlightToken &&
          target.token != _lastCompletedHighlightToken) {
        _scheduleAyahHighlight((
          surah: target.surah,
          verse: target.verse,
          token: target.token,
        ));
      }
    } else if (_activeHighlightToken != null) {
      _clearAyahHighlight();
    }
  }

  void _clearAyahHighlight() {
    _activeHighlightToken = null;
    _ayahHighlightController?.stop();
    if (_ayahHighlightRectsNotifier?.value.isNotEmpty ?? false) {
      _ayahHighlightRectsNotifier!.value = const [];
    }
  }

  void _scheduleAyahHighlight(
    ({int surah, int verse, int token}) target,
  ) {
    final wasCreated = _ayahHighlightController == null;
    _ensureHighlightController();
    _activeHighlightToken = target.token;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _activeHighlightToken != target.token) return;
      _ensureHitTesterEntries();
      final wordBoxes = _hitTester.getWordBoxes(textKey: _textKey);
      final verseEndBoxes = _hitTester.getVerseEndBoxes(textKey: _textKey);
      final rrects = MushafOverlayCalculator.computeAyahHighlightRRects(
        wordBoxes: wordBoxes,
        verseEndBoxes: verseEndBoxes,
        surah: target.surah,
        verse: target.verse,
      );
      if (rrects.isEmpty) {
        _clearAyahHighlight();
        _lastCompletedHighlightToken = target.token;
        widget.onAyahHighlightCompleted?.call(target.token);
        return;
      }
      if (wasCreated) {
        setState(() {});
      }
      _scrollAyahIntoViewIfNeeded(rrects);
      _ayahHighlightRectsNotifier!.value = rrects;
      _ayahHighlightController!.forward(from: 0.0);
    });
  }

  void _scrollAyahIntoViewIfNeeded(List<RRect> rrects) {
    if (!_verticalScrollController.hasClients) return;
    final position = _verticalScrollController.position;
    if (position.maxScrollExtent <= 0) return;

    var minTop = rrects.first.top;
    var maxBottom = rrects.first.bottom;
    for (var i = 1; i < rrects.length; i++) {
      if (rrects[i].top < minTop) minTop = rrects[i].top;
      if (rrects[i].bottom > maxBottom) maxBottom = rrects[i].bottom;
    }

    final pageBox = context.findRenderObject() as RenderBox?;
    final globalMid = _hitTester.localRectToGlobal(
      textKey: _textKey,
      localRect: Rect.fromLTRB(0, minTop, 1, maxBottom),
    );
    if (pageBox == null || globalMid == null) return;

    final viewportTop = pageBox.localToGlobal(Offset.zero).dy;
    final ayahYInScroll = (globalMid.center.dy - viewportTop) + position.pixels;
    final targetOffset = (ayahYInScroll - position.viewportDimension * 0.5)
        .clamp(0.0, position.maxScrollExtent);
    _verticalScrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
    );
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

  Future<void> _ensureTopicsLoaded() async {
    final repo = widget.topicsRepository ?? TopicsRepository.instance;
    if (repo.isLoaded) return;
    final token = ++_topicsLoadToken;
    await repo.ensureLoaded();
    if (!mounted || token != _topicsLoadToken || !widget.showTopics) return;
    setState(() {
      _cachedBuiltSpans = null;
    });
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

    if (!needUnderline && (_underlineNotifier?.value.isNotEmpty ?? false)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _underlineNotifier?.value = const [];
      });
    }
    if (!needMask && (_maskNotifier?.value.isNotEmpty ?? false)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _maskNotifier?.value = const [];
      });
    }
    if (!needUnderline && !needMask) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _ensureHitTesterEntries();
      final boxes = _hitTester.getWordBoxes(textKey: _textKey);
      if (boxes.isEmpty) {
        if (_underlineNotifier?.value.isNotEmpty ?? false) {
          _underlineNotifier!.value = const [];
        }
        if (_maskNotifier?.value.isNotEmpty ?? false) {
          _maskNotifier!.value = const [];
        }
        return;
      }

      if (needMask) {
        _ensureMaskNotifier().value = MushafOverlayCalculator.computeMaskRects(
          boxes: boxes,
          isAyahRevealed: _isAyahRevealed,
        );
      }

      if (!needUnderline) return;
      _ensureUnderlineNotifier().value =
          MushafOverlayCalculator.computeUnderlineSegments(
        boxes: boxes,
        observations: widget.observations,
        showGharib: widget.showGharib,
        gharibGlyphRanges: _gharibGlyphRanges,
        isAyahRevealed: _isAyahRevealed,
      );
    });
  }

  Color? _topicBackgroundColor(int surah, int verse, AppPalette palette) {
    if (!widget.showTopics) return null;
    if (widget.maskUnrevealedAyahs && !_isAyahRevealed(surah, verse)) {
      return null;
    }
    final repo = widget.topicsRepository ?? TopicsRepository.instance;
    final entry = repo.topicForAyahSync(surah, verse);
    if (entry == null) return null;
    final base = entry.colorFor(isDark: palette.isDark);
    return palette.isDark ? base : base.withValues(alpha: 0.78);
  }

  TextStyle? _highlightStyleForWord(WordPosition pos, AppPalette palette) {
    if (widget.maskUnrevealedAyahs && !_isAyahRevealed(pos.surah, pos.verse)) {
      return const TextStyle(color: Colors.transparent);
    }
    final topicBg = _topicBackgroundColor(pos.surah, pos.verse, palette);
    TextStyle? fgStyle;
    if (widget.displayMode != ObservationDisplayMode.off) {
      if (widget.observations.isNotEmpty) {
        final matchedObs = MushafOverlayCalculator.matchObservationAt(
          widget.observations,
          pos,
        );
        if (matchedObs != null) {
          fgStyle = _styleForObservation(matchedObs);
        }
      }
      if (fgStyle == null &&
          widget.showGharib &&
          _gharibGlyphRanges.isNotEmpty &&
          MushafOverlayCalculator.isGharibWord(_gharibGlyphRanges, pos)) {
        fgStyle = _styleForGharib();
      }
    }
    if (topicBg == null) return fgStyle;
    if (fgStyle == null) return TextStyle(backgroundColor: topicBg);
    return fgStyle.copyWith(
      backgroundColor: fgStyle.backgroundColor ?? topicBg,
    );
  }

  TextStyle? _highlightStyleForVerseEnd(
    int surah,
    int verse,
    int wordCount,
    AppPalette palette,
  ) {
    if (widget.maskUnrevealedAyahs && !_isAyahRevealed(surah, verse)) {
      return null;
    }
    final topicBg = _topicBackgroundColor(surah, verse, palette);
    TextStyle? obsStyle;
    if (wordCount > 0 &&
        widget.observations.isNotEmpty &&
        widget.displayMode != ObservationDisplayMode.off) {
      final lastWord = WordPosition(
        surah: surah,
        verse: verse,
        wordIndex: wordCount - 1,
      );
      MemorizationObservation? matchedObs;
      for (final obs in widget.observations) {
        if (obs.contains(lastWord) &&
            (obs.end.surah > surah || obs.end.verse > verse)) {
          matchedObs = obs;
        }
      }
      if (matchedObs != null) {
        obsStyle = _styleForObservation(matchedObs);
      }
    }
    if (topicBg == null) return obsStyle;
    if (obsStyle == null) return TextStyle(backgroundColor: topicBg);
    return obsStyle.copyWith(
      backgroundColor: obsStyle.backgroundColor ?? topicBg,
    );
  }

  /// Returns a tight square global [Rect] centered on a visible ayah number
  /// ornament on this page (preferring one near the vertical center), or `null`
  /// if none is laid out yet.
  Rect? findTourAyahNumberGlobalRect() {
    final pageRect = _visiblePageGlobalRect();
    if (pageRect == null) return null;

    _ensureHitTesterEntries();
    final boxes = _hitTester.getVerseEndBoxes(textKey: _textKey);
    if (boxes.isEmpty) return null;

    Rect? bestRect;
    var bestDistance = double.infinity;
    final targetY = pageRect.center.dy;
    for (final box in boxes) {
      final globalRect = _hitTester.localRectToGlobal(
        textKey: _textKey,
        localRect: box.rect,
      );
      if (globalRect == null || !pageRect.contains(globalRect.center)) continue;
      final dist = (globalRect.center.dy - targetY).abs();
      if (dist < bestDistance) {
        bestDistance = dist;
        bestRect = globalRect;
      }
    }
    if (bestRect == null) return null;

    final diameter =
        (math.max(bestRect.width, bestRect.height) + 12.0).clamp(40.0, 50.0);
    return Rect.fromCenter(
      center: bestRect.center,
      width: diameter,
      height: diameter,
    );
  }

  /// Returns a global [Rect] framing a 1–2 word sample phrase near the middle
  /// of this page for the product tour, or `null` if not laid out yet.
  Rect? findTourWordPhraseGlobalRect() {
    final pageRect = _visiblePageGlobalRect();
    if (pageRect == null) return null;

    _ensureHitTesterEntries();
    final boxes = _hitTester.getWordBoxes(textKey: _textKey);
    if (boxes.isEmpty) return null;

    var bestIndex = -1;
    Rect? bestGlobal;
    var bestScore = double.infinity;
    final target = pageRect.center;
    for (var i = 0; i < boxes.length; i++) {
      final globalRect = _hitTester.localRectToGlobal(
        textKey: _textKey,
        localRect: boxes[i].rect,
      );
      if (globalRect == null || !pageRect.contains(globalRect.center)) continue;
      final dx = globalRect.center.dx - target.dx;
      final dy = (globalRect.center.dy - target.dy) * 2.5;
      final score = dx * dx + dy * dy;
      if (score < bestScore) {
        bestScore = score;
        bestIndex = i;
        bestGlobal = globalRect;
      }
    }
    if (bestIndex < 0 || bestGlobal == null) return null;

    final anchorPos = boxes[bestIndex].position;
    var phraseRect = bestGlobal;
    for (final neighborIdx in [bestIndex + 1, bestIndex - 1]) {
      if (neighborIdx < 0 || neighborIdx >= boxes.length) continue;
      final neighbor = boxes[neighborIdx];
      if (neighbor.position.surah != anchorPos.surah ||
          neighbor.position.verse != anchorPos.verse) {
        continue;
      }
      final neighborGlobal = _hitTester.localRectToGlobal(
        textKey: _textKey,
        localRect: neighbor.rect,
      );
      if (neighborGlobal == null) continue;
      if ((neighborGlobal.center.dy - bestGlobal.center.dy).abs() < 8.0) {
        phraseRect = phraseRect.expandToInclude(neighborGlobal);
        break;
      }
    }

    final h = phraseRect.height;
    return Rect.fromLTRB(
      phraseRect.left - 8.0,
      phraseRect.top + h * 0.14,
      phraseRect.right + 8.0,
      phraseRect.bottom - h * 0.06,
    );
  }

  Rect? _visiblePageGlobalRect() {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  void _invalidateFittedFontSize() {
    _cachedRawFontSize = null;
    _cachedFitWidth = null;
    _cachedTextScaler = null;
    _cachedFittedFontSize = null;
  }

  void _onSystemFontsChanged() {
    _hitTester.invalidate();
    if (!mounted || _cachedFittedFontSize == null) return;
    final previous = _cachedFittedFontSize!;
    final rawFontSize = _cachedRawFontSize;
    final maxWidth = _cachedFitWidth;
    final textScaler = _cachedTextScaler;
    _cachedFittedFontSize = null;
    if (rawFontSize != null && maxWidth != null && textScaler != null) {
      final recomputed = _fitFontSizeForWidth(
        rawFontSize: rawFontSize,
        maxWidth: maxWidth,
        textScaler: textScaler,
      );
      if ((recomputed - previous).abs() > 0.01) {
        setState(() {});
      }
    }
  }

  ({double fontSize, double lineHeightMultiplier}) _effectiveTextMetrics({
    required double contentWidth,
    required TextScaler textScaler,
  }) {
    final isPortrait =
        MediaQuery.orientationOf(context) == Orientation.portrait;
    final baseFontSize = (widget.pageNumber == 1 || widget.pageNumber == 2)
        ? 25.0
        : qcfBaseFontSize;
    final rawFontSize = isPortrait
        ? baseFontSize * widget.sp
        : (widget.pageNumber == 1 || widget.pageNumber == 2)
            ? 20.0 * widget.sp
            : 18.0 * widget.sp;
    final fontSize = _fitFontSizeForWidth(
      rawFontSize: rawFontSize,
      maxWidth: contentWidth,
      textScaler: textScaler,
    );
    final lineHeightMultiplier = isPortrait
        ? (widget.pageNumber == 1 || widget.pageNumber == 2)
            ? 2.2 * widget.h
            : widget.theme.verseHeight * widget.h
        : 4.0 * widget.h;
    return (fontSize: fontSize, lineHeightMultiplier: lineHeightMultiplier);
  }

  double _fitFontSizeForWidth({
    required double rawFontSize,
    required double maxWidth,
    required TextScaler textScaler,
  }) {
    if (maxWidth <= 0 || _pageData.paragraphs.isEmpty) {
      return rawFontSize;
    }
    if (_cachedRawFontSize == rawFontSize &&
        _cachedFitWidth == maxWidth &&
        _cachedTextScaler == textScaler &&
        _cachedFittedFontSize != null) {
      return _cachedFittedFontSize!;
    }
    final fitted = _computeFittedFontSize(
      rawFontSize: rawFontSize,
      maxWidth: maxWidth,
      textScaler: textScaler,
    );
    _cachedRawFontSize = rawFontSize;
    _cachedFitWidth = maxWidth;
    _cachedTextScaler = textScaler;
    _cachedFittedFontSize = fitted;
    return fitted;
  }

  double _computeFittedFontSize({
    required double rawFontSize,
    required double maxWidth,
    required TextScaler textScaler,
  }) {
    final style = TextStyle(
      fontFamily: _pageData.pageFont,
      package: 'qcf_quran',
      fontSize: rawFontSize,
      letterSpacing: widget.theme.letterSpacing,
      wordSpacing: widget.theme.wordSpacing,
    );
    final painter = TextPainter(
      locale: const Locale('ar'),
      textDirection: TextDirection.rtl,
      textScaler: textScaler,
    );
    // Ignore paragraphs where qcfData omitted '\n' between Mushaf lines
    // (>31 em vs <=17.5 em for all single lines across the 604 pages).
    final multiLineThreshold = rawFontSize * 24.0;
    var widestSingleLine = 0.0;
    for (final para in _pageData.paragraphs) {
      painter.text = TextSpan(text: para, style: style);
      painter.layout();
      final w = painter.width;
      if (w <= multiLineThreshold && w > widestSingleLine) {
        widestSingleLine = w;
      }
    }
    painter.dispose();

    const safetyMargin = 1.5;
    if (widestSingleLine <= maxWidth - safetyMargin || widestSingleLine <= 0) {
      return rawFontSize;
    }
    return rawFontSize * ((maxWidth - safetyMargin) / widestSingleLine);
  }

  void _updateSelection(
    WordSelectionRange? next, {
    bool notifyBuildSafe = false,
  }) {
    final isTapMode = widget.selectionMode == WordSelectionMode.tapHandles;
    final wasActive = _selection != null;
    _selection = next;
    if (next == null) {
      _dragAnchor = null;
      _isDraggingHandle = false;
      if (_selectionRectsNotifier?.value.isNotEmpty ?? false) {
        _selectionRectsNotifier!.value = const [];
      }
      if (_selectionLayout != null) {
        if (notifyBuildSafe) {
          _selectionLayout = null;
        } else {
          setState(() => _selectionLayout = null);
        }
      }
      if (wasActive && isTapMode) {
        final onChanged = widget.onSelectionActiveChanged;
        if (onChanged != null) {
          if (notifyBuildSafe) {
            WidgetsBinding.instance
                .addPostFrameCallback((_) => onChanged(false));
          } else {
            onChanged(false);
          }
        }
      }
      return;
    }

    _ensureHitTesterEntries();
    final boxes = _hitTester.getWordBoxes(textKey: _textKey);
    if (!isTapMode) {
      final rects = [
        for (final box in boxes)
          if (next.contains(box.position))
            MushafOverlayCalculator.trimGlyphLineRect(box.rect),
      ];
      if (!wasActive) {
        setState(() {});
      }
      _ensureSelectionRectsNotifier().value = rects;
      return;
    }

    final selectedBoxes = <WordHitBox>[
      for (final box in boxes)
        if (next.contains(box.position)) box,
    ];
    if (selectedBoxes.isEmpty) {
      _selection = null;
      _dragAnchor = null;
      _isDraggingHandle = false;
      if (_selectionRectsNotifier?.value.isNotEmpty ?? false) {
        _selectionRectsNotifier!.value = const [];
      }
      if (_selectionLayout != null) {
        setState(() => _selectionLayout = null);
      }
      if (wasActive) {
        widget.onSelectionActiveChanged?.call(false);
      }
      return;
    }

    final rects = <Rect>[
      for (final b in selectedBoxes)
        MushafOverlayCalculator.trimGlyphLineRect(b.rect),
    ];
    var union = rects.first;
    for (var i = 1; i < rects.length; i++) {
      union = union.expandToInclude(rects[i]);
    }
    _ensureSelectionRectsNotifier().value = rects;
    setState(() {
      _selectionLayout = (
        startRect: rects.first,
        endRect: rects.last,
        unionBounds: union,
      );
    });
    if (!wasActive) {
      widget.onSelectionActiveChanged?.call(true);
    }
  }

  MemorizationObservation? _findOverlappingForSelection(
    WordSelectionRange sel,
  ) {
    if (widget.onIncrementRepeat == null) return null;
    final ordered = sel.start <= sel.end
        ? (sel.start, sel.end)
        : (sel.end, sel.start);
    if (widget.onFindOverlappingObservation != null) {
      return widget.onFindOverlappingObservation!(ordered.$1, ordered.$2);
    }
    for (final obs in widget.observations) {
      if (obs.start <= ordered.$2 && obs.end >= ordered.$1) {
        return obs;
      }
    }
    return null;
  }

  void _onHandleDragStart(bool isStartHandle) {
    final sel = _selection;
    if (sel == null) return;
    HapticFeedback.selectionClick();
    _dragAnchor = isStartHandle ? sel.end : sel.start;
    setState(() => _isDraggingHandle = true);
  }

  void _onHandleDragUpdate(Offset globalPosition) {
    final anchor = _dragAnchor;
    if (anchor == null) return;
    _ensureHitTesterEntries();
    final word = _hitTester.hitTest(
      textKey: _textKey,
      globalPosition: globalPosition,
    );
    if (word == null || !_isAyahRevealed(word.surah, word.verse)) return;
    final next = WordSelectionRange(anchor: anchor, focus: word);
    if (_selection != null &&
        next.start == _selection!.start &&
        next.end == _selection!.end) {
      return;
    }
    HapticFeedback.selectionClick();
    _updateSelection(next);
  }

  void _onHandleDragEnd() {
    _dragAnchor = null;
    if (_isDraggingHandle) {
      setState(() => _isDraggingHandle = false);
    }
  }

  Future<void> _recordSelectionType(ObservationType type) async {
    final sel = _selection;
    if (sel == null) return;
    _updateSelection(null);

    final created = await widget.onCreateObservation(
      sel.start,
      sel.end,
      type,
      null,
    );
    if (type == ObservationType.mutashabihat && mounted) {
      await _offerGroupLinkForCreated(created, sel.start, sel.end);
    }
  }

  Future<void> _repeatOverlappingSelection(
    MemorizationObservation overlapping,
  ) async {
    _updateSelection(null);
    await widget.onIncrementRepeat?.call(overlapping);
  }

  Future<void> _pickObservationForSelection() async {
    final sel = _selection;
    if (sel == null) return;
    final overlapping = _findOverlappingForSelection(sel);

    final result = await showObservationPickerSheet(
      context: context,
      pageNumber: widget.pageNumber,
      a: sel.start,
      b: sel.end,
      overlappingObservation: overlapping,
      canToggleMastered: widget.onSetMastered != null,
    );
    if (!mounted) return;

    _updateSelection(null);

    if (result == null) return;
    switch (result) {
      case RepeatExistingObservationResult():
        if (overlapping != null) {
          await widget.onIncrementRepeat?.call(overlapping);
        }
      case ToggleMasteredExistingObservationResult():
        if (overlapping != null) {
          await widget.onSetMastered?.call(
            overlapping,
            !overlapping.isMastered,
          );
        }
      case EditExistingObservationResult():
        if (overlapping != null) {
          await showObservationActionSheet(
            context: context,
            observation: overlapping,
            onUpdate: (type, note) =>
                widget.onUpdateObservation(overlapping, type, note),
            onDelete: () => widget.onDeleteObservation(overlapping),
          );
        }
      case DeleteExistingObservationResult():
        if (overlapping != null) {
          await widget.onDeleteObservation(overlapping);
        }
      case CreateObservationResult(:final type, :final note):
        final created = await widget.onCreateObservation(
          sel.start,
          sel.end,
          type,
          note,
        );
        if (type == ObservationType.mutashabihat && mounted) {
          await _offerGroupLinkForCreated(created, sel.start, sel.end);
        }
    }
  }

  void _onLongPressStart(LongPressStartDetails details) {
    _ensureHitTesterEntries();
    final word = _hitTester.hitTest(
      textKey: _textKey,
      globalPosition: details.globalPosition,
    );
    if (word == null || !_isAyahRevealed(word.surah, word.verse)) return;
    HapticFeedback.selectionClick();
    _updateSelection(WordSelectionRange.single(word));
  }

  void _onLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    final sel = _selection;
    if (sel == null) return;
    _ensureHitTesterEntries();
    final word = _hitTester.hitTest(
      textKey: _textKey,
      globalPosition: details.globalPosition,
    );
    if (word != null &&
        word != sel.focus &&
        _isAyahRevealed(word.surah, word.verse)) {
      _updateSelection(sel.extendTo(word));
    }
  }

  Future<void> _onLongPressEnd(LongPressEndDetails details) =>
      _pickObservationForSelection();

  void _onLongPressCancel() {
    if (_selection != null) {
      _updateSelection(null);
    }
  }

  Future<void> _offerGroupLinkForCreated(
    MemorizationObservation? created,
    WordPosition a,
    WordPosition b,
  ) async {
    var target = created;
    if (target == null || target.id == null) {
      final ordered = a <= b ? (a, b) : (b, a);
      final pageObs =
          await ObservationRepository.instance.getObservationsForPage(
        widget.pageNumber,
      );
      if (!mounted) return;
      for (final obs in pageObs.reversed) {
        if (obs.type == ObservationType.mutashabihat &&
            obs.start == ordered.$1 &&
            obs.end == ordered.$2 &&
            obs.id != null) {
          target = obs;
          break;
        }
      }
    }
    if (target == null || target.id == null) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) {
      await showMutashabihatLinkSheet(context: context, observation: target);
      return;
    }
    _showMutashabihatCreatedSnackBar(messenger, target);
  }

  void _showMutashabihatCreatedSnackBar(
    ScaffoldMessengerState messenger,
    MemorizationObservation created,
  ) {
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
                    observation: created,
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
                onPressed: messenger.hideCurrentSnackBar,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _onTapUp(TapUpDetails details) async {
    if (_selection != null) {
      if (widget.selectionMode == WordSelectionMode.tapHandles) {
        _updateSelection(null);
      }
      return;
    }

    _ensureHitTesterEntries();
    final ayah = _hitTester.hitTestAyah(
      textKey: _textKey,
      globalPosition: details.globalPosition,
    );
    if (ayah != null) {
      if (!_isAyahRevealed(ayah.surah, ayah.verse)) return;
      final obsNotifier = _observationsNotifier ??=
          ValueNotifier<List<MemorizationObservation>>(widget.observations);
      obsNotifier.value = widget.observations;
      final target = await showAyahDetailSheet(
        context: context,
        pageNumber: widget.pageNumber,
        surah: ayah.surah,
        verse: ayah.verse,
        observationsListenable: obsNotifier,
        onUpdateObservation: widget.onUpdateObservation,
        onDeleteObservation: widget.onDeleteObservation,
        onIncrementRepeat: widget.onIncrementRepeat,
        onSetMastered: widget.onSetMastered,
      );
      if (target != null) {
        widget.onSelectAyahTarget?.call(target);
      }
      return;
    }

    if (widget.selectionMode != WordSelectionMode.tapHandles) return;

    final word = _hitTester.hitTestWordExact(
      textKey: _textKey,
      globalPosition: details.globalPosition,
    );
    if (word == null || !_isAyahRevealed(word.surah, word.verse)) return;

    HapticFeedback.selectionClick();
    _updateSelection(WordSelectionRange.single(word));
  }

  bool _hasPageLevelWordStyling(AppPalette palette) {
    if (widget.maskUnrevealedAyahs || widget.showTopics) return true;
    if (widget.displayMode != ObservationDisplayMode.off &&
        (widget.observations.isNotEmpty ||
            (widget.showGharib && _gharibGlyphRanges.isNotEmpty))) {
      return true;
    }
    return false;
  }

  bool _verseNeedsPerWordStyling(int surah, int verse, AppPalette palette) {
    if (widget.maskUnrevealedAyahs && !_isAyahRevealed(surah, verse)) {
      return true;
    }
    if (widget.showTopics &&
        _topicBackgroundColor(surah, verse, palette) != null) {
      return true;
    }
    if (widget.displayMode != ObservationDisplayMode.off) {
      if (widget.showGharib &&
          _gharibGlyphRanges.containsKey('$surah:$verse')) {
        return true;
      }
      for (final obs in widget.observations) {
        final afterStart = obs.start.surah < surah ||
            (obs.start.surah == surah && obs.start.verse <= verse);
        final beforeEnd = obs.end.surah > surah ||
            (obs.end.surah == surah && obs.end.verse >= verse);
        if (afterStart && beforeEnd) return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.pageNumber < 1 || widget.pageNumber > totalPagesCount) {
      return Center(child: Text('Invalid page number: ${widget.pageNumber}'));
    }

    final screenSize = MediaQuery.sizeOf(context);
    final textScaler = MediaQuery.textScalerOf(context);
    final palette = AppColors.of(context);
    final contentWidth =
        math.max(120.0, screenSize.width - widget.horizontalPadding * 2);
    final textMetrics = _effectiveTextMetrics(
      contentWidth: contentWidth,
      textScaler: textScaler,
    );

    if (_cachedBuiltSpans == null ||
        _cachedScreenSize != screenSize ||
        _cachedPalette != palette) {
      _cachedScreenSize = screenSize;
      _cachedPalette = palette;
      final hasStyling = _hasPageLevelWordStyling(palette);
      _cachedBuiltSpans = buildQcfPageSpans(
        context: context,
        pageData: _pageData,
        theme: widget.theme,
        sp: widget.sp,
        h: widget.h,
        verseNeedsPerWordStyling: hasStyling
            ? (surah, verse) => _verseNeedsPerWordStyling(surah, verse, palette)
            : (_, _) => false,
        wordHighlightStyle: (pos) => _highlightStyleForWord(pos, palette),
        verseEndHighlightStyle: (surah, verse, wordCount) =>
            _highlightStyleForVerseEnd(surah, verse, wordCount, palette),
      );
    }

    Widget pageContent = Text.rich(
      TextSpan(children: _cachedBuiltSpans!),
      key: _textKey,
      locale: const Locale('ar'),
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
      style: TextStyle(
        fontFamily: _pageData.pageFont,
        package: 'qcf_quran',
        fontSize: textMetrics.fontSize,
        color: widget.theme.verseTextColor,
        height: textMetrics.lineHeightMultiplier,
        letterSpacing: widget.theme.letterSpacing,
        wordSpacing: widget.theme.wordSpacing,
      ),
    );

    final showUnderline =
        widget.displayMode == ObservationDisplayMode.underline &&
            (widget.observations.isNotEmpty ||
                (widget.showGharib && _gharibGlyphRanges.isNotEmpty));
    if (showUnderline) {
      pageContent = CustomPaint(
        painter: MushafDottedUnderlinePainter(
          segmentsListenable: _ensureUnderlineNotifier(),
        ),
        child: pageContent,
      );
    }

    if (widget.maskUnrevealedAyahs) {
      pageContent = CustomPaint(
        painter: MushafWordMaskPainter(
          rectsListenable: _ensureMaskNotifier(),
          color: palette.borderSubtle.withValues(alpha: 0.52),
        ),
        child: pageContent,
      );
    }

    if (_selection != null) {
      pageContent = CustomPaint(
        painter: MushafSelectionPainter(
          rectsListenable: _ensureSelectionRectsNotifier(),
          color: Color.alphaBlend(
            palette.selectionTint,
            palette.paperBg,
          ),
        ),
        child: pageContent,
      );
    }

    if (_ayahHighlightController != null &&
        _ayahHighlightRectsNotifier != null) {
      pageContent = CustomPaint(
        painter: MushafAyahHighlightPainter(
          rectsListenable: _ayahHighlightRectsNotifier!,
          opacity: _ayahHighlightOpacity!,
          color: palette.accentGreen.withValues(alpha: 0.25),
        ),
        child: pageContent,
      );
    }

    final isTapMode = widget.selectionMode == WordSelectionMode.tapHandles;
    final selectionLayout = _selectionLayout;
    final activeSelection = _selection;
    final overlapping =
        isTapMode && activeSelection != null && !_isDraggingHandle
            ? _findOverlappingForSelection(activeSelection)
            : null;

    return SingleChildScrollView(
      controller: _verticalScrollController,
      primary: false,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: widget.horizontalPadding),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTapUp: _onTapUp,
              onLongPressStart: isTapMode ? null : _onLongPressStart,
              onLongPressMoveUpdate:
                  isTapMode ? null : _onLongPressMoveUpdate,
              onLongPressEnd: isTapMode ? null : _onLongPressEnd,
              onLongPressCancel: isTapMode ? null : _onLongPressCancel,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: screenSize.height),
                child: SizedBox(
                  width: double.infinity,
                  child: pageContent,
                ),
              ),
            ),
            if (isTapMode &&
                activeSelection != null &&
                selectionLayout != null)
              Positioned.fill(
                child: MushafSelectionOverlay(
                  startRect: selectionLayout.startRect,
                  endRect: selectionLayout.endRect,
                  unionBounds: selectionLayout.unionBounds,
                  pageWidth: contentWidth,
                  viewportHeight: screenSize.height,
                  scrollController: _verticalScrollController,
                  isDraggingHandle: _isDraggingHandle,
                  overlappingObservation: overlapping,
                  onHandleDragStart: _onHandleDragStart,
                  onHandleDragUpdate: _onHandleDragUpdate,
                  onHandleDragEnd: _onHandleDragEnd,
                  onSelectType: _recordSelectionType,
                  onRepeatExisting: overlapping != null
                      ? () => _repeatOverlappingSelection(overlapping)
                      : () {},
                  onOpenNoteSheet: _pickObservationForSelection,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
