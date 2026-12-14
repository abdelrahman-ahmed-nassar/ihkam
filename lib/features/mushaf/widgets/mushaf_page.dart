import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/theme/app_colors.dart';
import '../../memorization/models/memorization_observation.dart';
import '../../memorization/widgets/observation_action_sheet.dart';
import '../../memorization/widgets/observation_picker_sheet.dart';
import '../utils/qcf_page_span_builder.dart';

/// Renders a single Mushaf page with per-word QCF spans, supporting
/// long-press-and-drag word range selection and tapping existing highlights.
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
  });

  @override
  State<MushafPage> createState() => _MushafPageState();
}

class _MushafPageState extends State<MushafPage> {
  final GlobalKey _textKey = GlobalKey();
  late QcfPageData _pageData;
  List<WordSpanEntry> _wordEntries = const [];

  WordPosition? _dragStart;
  WordPosition? _dragEnd;

  @override
  void initState() {
    super.initState();
    _pageData = _buildPageData(widget.pageNumber);
  }

  @override
  void didUpdateWidget(covariant MushafPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageNumber != widget.pageNumber) {
      _pageData = _buildPageData(widget.pageNumber);
      _dragStart = null;
      _dragEnd = null;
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

  bool _isInActiveSelection(WordPosition pos) {
    final start = _dragStart;
    final end = _dragEnd;
    if (start == null || end == null) return false;
    final lo = start <= end ? start : end;
    final hi = start <= end ? end : start;
    return pos >= lo && pos <= hi;
  }

  Color? _backgroundColorForWord(WordPosition pos) {
    if (_isInActiveSelection(pos)) return AppColors.selectionTint;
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
    if (_isInActiveSelection(lastWord)) {
      final hi = (_dragStart! <= _dragEnd!) ? _dragEnd! : _dragStart!;
      if (hi.surah > surah || hi.verse > verse) {
        return AppColors.selectionTint;
      }
    }
    for (final obs in widget.observations) {
      if (obs.contains(lastWord) &&
          (obs.end.surah > surah || obs.end.verse > verse)) {
        return obs.type.markerColor;
      }
    }
    return null;
  }

  RenderParagraph? _findRenderParagraph() {
    RenderObject? ro = _textKey.currentContext?.findRenderObject();
    while (ro != null && ro is! RenderParagraph) {
      RenderObject? child;
      ro.visitChildren((c) => child ??= c);
      ro = child;
    }
    return ro is RenderParagraph ? ro : null;
  }

  WordPosition? _wordAtGlobalPosition(Offset globalPos) {
    final paragraph = _findRenderParagraph();
    if (paragraph == null || _wordEntries.isEmpty) return null;

    final localPos = paragraph.globalToLocal(globalPos);
    if (!paragraph.paintBounds.inflate(12).contains(localPos)) return null;

    final textPos = paragraph.getPositionForOffset(localPos);
    final offset = textPos.affinity == TextAffinity.upstream && textPos.offset > 0
        ? textPos.offset - 1
        : textPos.offset;

    // Binary search sorted _wordEntries by half-open [startOffset, endOffset).
    var lo = 0;
    var hi = _wordEntries.length - 1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      final entry = _wordEntries[mid];
      if (offset < entry.startOffset) {
        hi = mid - 1;
      } else if (offset >= entry.endOffset) {
        lo = mid + 1;
      } else {
        return entry.position;
      }
    }

    // Snap to nearest adjacent word when pointer is on a newline or verse marker.
    if (lo >= _wordEntries.length) return _wordEntries.last.position;
    if (hi < 0) return _wordEntries.first.position;
    final distLo = (_wordEntries[lo].startOffset - offset).abs();
    final distHi = (offset - (_wordEntries[hi].endOffset - 1)).abs();
    return (distLo <= distHi ? _wordEntries[lo] : _wordEntries[hi]).position;
  }

  void _onLongPressStart(LongPressStartDetails details) {
    final word = _wordAtGlobalPosition(details.globalPosition);
    if (word == null) return;
    HapticFeedback.selectionClick();
    setState(() {
      _dragStart = word;
      _dragEnd = word;
    });
  }

  void _onLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    if (_dragStart == null) return;
    final word = _wordAtGlobalPosition(details.globalPosition);
    if (word != null && word != _dragEnd) {
      setState(() => _dragEnd = word);
    }
  }

  Future<void> _onLongPressEnd(LongPressEndDetails details) async {
    final start = _dragStart;
    final end = _dragEnd;
    if (start == null || end == null) return;

    final result = await showObservationPickerSheet(
      context: context,
      pageNumber: widget.pageNumber,
      a: start,
      b: end,
    );
    if (!mounted) return;

    setState(() {
      _dragStart = null;
      _dragEnd = null;
    });

    if (result != null) {
      await widget.onCreateObservation(start, end, result.type, result.note);
    }
  }

  void _onLongPressCancel() {
    if (_dragStart != null || _dragEnd != null) {
      setState(() {
        _dragStart = null;
        _dragEnd = null;
      });
    }
  }

  Future<void> _onTapUp(TapUpDetails details) async {
    final word = _wordAtGlobalPosition(details.globalPosition);
    if (word == null) return;

    MemorizationObservation? matched;
    for (final obs in widget.observations) {
      if (obs.contains(word)) {
        matched = obs;
      }
    }
    if (matched == null) return;

    await showObservationActionSheet(
      context: context,
      observation: matched,
      onUpdate: (type, note) => widget.onUpdateObservation(matched!, type, note),
      onDelete: () => widget.onDeleteObservation(matched!),
    );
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
