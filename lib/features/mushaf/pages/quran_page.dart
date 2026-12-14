import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:qcf_quran/qcf_quran.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/quran/quran_metadata.dart';
import '../../memorization/data/observation_repository.dart';
import '../../memorization/models/memorization_observation.dart';
import '../../memorization/pages/analytics_page.dart';
import '../../memorization/pages/flashcards_page.dart';
import '../../memorization/pages/observations_page.dart';
import '../widgets/index_sheet/quran_index_sheet.dart';
import '../widgets/mushaf_page.dart';
import '../widgets/mushaf_settings_drawer.dart';
import '../widgets/mushaf_top_hud.dart';

class QuranPage extends StatefulWidget {
  static const lastPageKey = 'last_read_page';
  static const showMarkersKey = 'show_markers';

  final int initialPageNumber;

  const QuranPage({super.key, this.initialPageNumber = 1});

  static int clampPage(int? page) => (page ?? 1).clamp(1, totalPagesCount);

  @override
  State<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends State<QuranPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late int _currentPage;
  late final PageController _pageController;
  final Map<int, List<MemorizationObservation>> _observationsByPage = {};
  final Set<int> _loadingPages = {};
  bool _showMarkers = true;

  @override
  void initState() {
    super.initState();
    _currentPage = QuranPage.clampPage(widget.initialPageNumber);
    _pageController = PageController(initialPage: _currentPage - 1);
    _loadShowMarkersPref();
    _preloadAround(_currentPage);
  }

  Future<void> _loadShowMarkersPref() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getBool(QuranPage.showMarkersKey);
    if (saved != null && saved != _showMarkers && mounted) {
      setState(() => _showMarkers = saved);
    }
  }

  Future<void> _setShowMarkers(bool value) async {
    if (value == _showMarkers) return;
    setState(() => _showMarkers = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(QuranPage.showMarkersKey, value);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _preloadAround(int page) {
    _loadObservationsForPage(page);
    if (page > 1 && !_observationsByPage.containsKey(page - 1)) {
      _loadObservationsForPage(page - 1);
    }
    if (page < totalPagesCount && !_observationsByPage.containsKey(page + 1)) {
      _loadObservationsForPage(page + 1);
    }
  }

  Future<void> _loadObservationsForPage(int page) async {
    if (_loadingPages.contains(page)) return;
    _loadingPages.add(page);
    try {
      final items =
          await ObservationRepository.instance.getObservationsForPage(page);
      if (!mounted) return;
      setState(() => _observationsByPage[page] = items);
    } finally {
      _loadingPages.remove(page);
    }
  }

  Future<void> _handleCreateObservation(
    int page,
    WordPosition a,
    WordPosition b,
    ObservationType type,
    String? note,
  ) async {
    final created = await ObservationRepository.instance.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: page,
        a: a,
        b: b,
        type: type,
        note: note,
      ),
    );
    if (!mounted) return;
    setState(() {
      final list =
          List<MemorizationObservation>.from(_observationsByPage[page] ?? []);
      list.add(created);
      _observationsByPage[page] = list;
    });
  }

  Future<void> _handleUpdateObservation(
    MemorizationObservation observation,
    ObservationType type,
    String? note,
  ) async {
    final id = observation.id;
    if (id == null) return;
    await ObservationRepository.instance.updateObservation(
      id,
      type: type,
      note: note,
    );
    if (!mounted) return;
    setState(() {
      final list = List<MemorizationObservation>.from(
        _observationsByPage[observation.pageNumber] ?? [],
      );
      final idx = list.indexWhere((o) => o.id == id);
      if (idx != -1) {
        list[idx] = list[idx].copyWith(
          type: type,
          note: note,
          clearNote: note == null,
        );
        _observationsByPage[observation.pageNumber] = list;
      }
    });
  }

  Future<void> _handleDeleteObservation(
    MemorizationObservation observation,
  ) async {
    final id = observation.id;
    if (id == null) return;
    await ObservationRepository.instance.deleteObservation(id);
    if (!mounted) return;
    setState(() {
      final list = List<MemorizationObservation>.from(
        _observationsByPage[observation.pageNumber] ?? [],
      );
      list.removeWhere((o) => o.id == id);
      _observationsByPage[observation.pageNumber] = list;
    });
  }

  Future<void> _savePage(int page) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(QuranPage.lastPageKey, page);
  }

  ({int surah, int juz}) _currentMeta() {
    final meta = pageMeta(_currentPage);
    return (surah: meta.startSurah, juz: meta.juzId);
  }

  Future<void> _openObservations() async {
    final targetPage = await Navigator.of(context).push<int>(
      MaterialPageRoute(builder: (_) => const ObservationsPage()),
    );
    if (!mounted) return;
    setState(() => _observationsByPage.clear());
    if (targetPage != null && targetPage != _currentPage) {
      final clamped = QuranPage.clampPage(targetPage);
      _pageController.jumpToPage(clamped - 1);
    } else {
      _preloadAround(_currentPage);
    }
  }

  Future<void> _openFlashcards() async {
    final targetPage = await Navigator.of(context).push<int>(
      MaterialPageRoute(builder: (_) => const FlashcardsPage()),
    );
    if (targetPage != null && targetPage != _currentPage) {
      final clamped = QuranPage.clampPage(targetPage);
      _pageController.jumpToPage(clamped - 1);
    }
  }

  Future<void> _openAnalytics() async {
    final targetPage = await Navigator.of(context).push<int>(
      MaterialPageRoute(builder: (_) => const AnalyticsPage()),
    );
    if (targetPage != null && targetPage != _currentPage) {
      final clamped = QuranPage.clampPage(targetPage);
      _pageController.jumpToPage(clamped - 1);
    }
  }

  Future<void> _openIndex(int initialTabIndex) async {
    final meta = _currentMeta();
    final targetPage = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.92,
        child: QuranIndexSheet(
          initialTabIndex: initialTabIndex,
          currentPage: _currentPage,
          currentSurah: meta.surah,
          currentJuz: meta.juz,
        ),
      ),
    );

    if (targetPage != null && targetPage != _currentPage) {
      final clamped = QuranPage.clampPage(targetPage);
      _pageController.jumpToPage(clamped - 1);
    } else {
      await _loadObservationsForPage(_currentPage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final meta = _currentMeta();
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: Colors.white,
        drawerEdgeDragWidth: 0,
        drawer: MushafSettingsDrawer(
          showMarkers: _showMarkers,
          onChangedShowMarkers: _setShowMarkers,
          onOpenReviewList: _openObservations,
          onOpenAnalytics: _openAnalytics,
          onOpenFlashcards: _openFlashcards,
        ),
        body: SafeArea(
          child: Column(
            children: [
              MushafTopHud(
                surahLabel:
                    '${convertToArabicNumber('${meta.surah}')} ${getSurahNameArabic(meta.surah)}',
                pageLabel: convertToArabicNumber('$_currentPage'),
                juzLabel: 'الجزء ${convertToArabicNumber('${meta.juz}')}',
                onOpenSettings: () => _scaffoldKey.currentState?.openDrawer(),
                onOpenIndex: _openIndex,
              ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final mq = MediaQuery.of(context);
                  final baseFontSize = mq.size.width < 360
                      ? 20.0
                      : mq.size.width >= 600
                          ? 15.0
                          : 23.1;
                  final verseHeight =
                      ((constraints.maxHeight * 0.97) /
                              (15 * baseFontSize * 1.sp * 1.h))
                          .clamp(1.0, 2.35);
                  return MediaQuery(
                    data: mq.copyWith(
                      size: constraints.biggest,
                      padding: EdgeInsets.zero,
                    ),
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: totalPagesCount,
                        onPageChanged: (index) {
                          final page = index + 1;
                          setState(() => _currentPage = page);
                          _savePage(page);
                          _preloadAround(page);
                        },
                        itemBuilder: (context, index) {
                          final page = index + 1;
                          return MushafPage(
                            pageNumber: page,
                            sp: 1.sp,
                            h: 1.h,
                            theme: QcfThemeData(verseHeight: verseHeight),
                            observations: _showMarkers
                                ? (_observationsByPage[page] ?? const [])
                                : const [],
                            onCreateObservation: (a, b, type, note) =>
                                _handleCreateObservation(page, a, b, type, note),
                            onUpdateObservation: _handleUpdateObservation,
                            onDeleteObservation: _handleDeleteObservation,
                          );
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
