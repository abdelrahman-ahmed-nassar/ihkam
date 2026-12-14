import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/theme/app_colors.dart';
import '../../memorization/models/memorization_observation.dart';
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

  const MushafPage({
    super.key,
    required this.pageNumber,
    this.theme = const QcfThemeData(),
    this.sp = 1.0,
    this.h = 1.0,
    this.observations = const [],
    required this.onCreateObservation,
    required this.onUpdateObservation,
    required this.onDeleteObservation,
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

  @override
  void initState() {
    super.initState();
    _pageData = _buildPageData(widget.pageNumber);
    _observationsNotifier = ValueNotifier(widget.observations);
  }

  @override
  void dispose() {
    _observationsNotifier.dispose();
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

  Color? _backgroundColorForWord(WordPosition pos) {
    if (_selection?.contains(pos) ?? false) return AppColors.selectionTint;
    Color? color;
    for (final obs in widget.observations) {
      if (obs.contains(pos)) {
        color = obs.type.markerColor;
      }
    }
    return color;
  }

  Color? _backgroundColorForVerseEnd(int surah, int verse, int wordCount) {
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
      return AppColors.selectionTint;
    }
    Color? color;
    for (final obs in widget.observations) {
      if (obs.contains(lastWord) &&
          (obs.end.surah > surah || obs.end.verse > verse)) {
        color = obs.type.markerColor;
      }
    }
    return color;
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
      wordBackgroundColor: _backgroundColorForWord,
      verseEndBackgroundColor: _backgroundColorForVerseEnd,
    );
    _wordEntries = built.wordEntries;
    _verseEndEntries = built.verseEndEntries;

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
    );
  }
}
