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
import '../utils/mushaf_overlay_calculator.dart';
import '../utils/mushaf_word_hit_tester.dart';
import '../utils/qcf_page_span_builder.dart';
import 'ayah_detail_sheet.dart';
import 'mushaf_painters.dart';

export 'mushaf_painters.dart';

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

  const MushafPage({
    super.key,
    required this.pageNumber,
    this.theme = const QcfThemeData(),
    this.sp = 1.0,
    this.h = 1.0,
    this.observations = const [],
    this.displayMode = ObservationDisplayMode.textColor,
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
  final ValueNotifier<List<MushafUnderlineSegment>> _underlineNotifier =
      ValueNotifier(const []);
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
        _maskNotifier.value = MushafOverlayCalculator.computeMaskRects(
          boxes: boxes,
          isAyahRevealed: _isAyahRevealed,
        );
      }

      if (!needUnderline) return;
      _underlineNotifier.value = MushafOverlayCalculator.computeUnderlineSegments(
        boxes: boxes,
        observations: widget.observations,
        showGharib: widget.showGharib,
        gharibGlyphRanges: _gharibGlyphRanges,
        isAyahRevealed: _isAyahRevealed,
      );
    });
  }

  TextStyle? _highlightStyleForWord(WordPosition pos) {
    if (!_isAyahRevealed(pos.surah, pos.verse)) {
      return const TextStyle(color: Colors.transparent);
    }
    if (widget.displayMode == ObservationDisplayMode.off) return null;
    final matchedObs = MushafOverlayCalculator.matchObservationAt(
      widget.observations,
      pos,
    );
    if (matchedObs != null) return _styleForObservation(matchedObs);
    return widget.showGharib &&
            MushafOverlayCalculator.isGharibWord(_gharibGlyphRanges, pos)
        ? _styleForGharib()
        : null;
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

    if (result == null) return;
    if (result.repeatExisting && overlapping != null) {
      await widget.onIncrementRepeat?.call(overlapping);
      return;
    }

    final created = await widget.onCreateObservation(
      sel.start,
      sel.end,
      result.type,
      result.note,
    );
    if (result.type == ObservationType.mutashabihat && mounted) {
      await _offerGroupLinkForCreated(created, sel.start, sel.end);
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
                        locale: const Locale('ar'),
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: _pageData.pageFont,
                          package: 'qcf_quran',
                          fontSize: isPortrait
                              ? baseFontSize
                              : (widget.pageNumber == 1 ||
                                      widget.pageNumber == 2)
                                  ? 20 * widget.sp
                                  : baseFontSize - (17 * widget.sp),
                          color: widget.theme.verseTextColor,
                          height: isPortrait
                              ? (widget.pageNumber == 1 ||
                                      widget.pageNumber == 2)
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
