import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/quran_metadata.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_controller.dart';
import '../../../core/update/app_update_checker.dart';
import '../../../core/utils/reading_wakelock.dart';
import '../../memorization/data/observation_repository.dart';
import '../../memorization/pages/analytics_page.dart';
import '../../memorization/pages/flashcards_page.dart';
import '../../memorization/pages/observations_page.dart';
import '../../memorization/pages/sessions_history_page.dart';
import '../../memorization/widgets/session_sheets.dart';
import '../controllers/mushaf_observation_controller.dart';
import '../data/bookmark_repository.dart';
import '../widgets/ayah_detail_sheet.dart';
import '../widgets/index_sheet/quran_index_sheet.dart';
import '../widgets/mushaf_page.dart';
import '../widgets/mushaf_product_tour.dart';
import '../widgets/mushaf_settings_drawer.dart';
import '../widgets/mushaf_top_hud.dart';
import 'about_page.dart';
import 'bookmarks_page.dart';
import 'mutashabihat_list_page.dart';
import 'settings_page.dart';
import 'tadabbur_list_page.dart';

class QuranPage extends StatefulWidget {
  static const lastPageKey = MushafObservationController.lastPageKey;
  static const showMarkersKey = MushafObservationController.showMarkersKey;
  static const displayModeKey = MushafObservationController.displayModeKey;
  static const visibleMarkerTypesKey =
      MushafObservationController.visibleMarkerTypesKey;

  final int initialPageNumber;
  final ObservationRepository? observationRepository;
  final BookmarkRepository? bookmarkRepository;

  const QuranPage({
    super.key,
    this.initialPageNumber = 1,
    this.observationRepository,
    this.bookmarkRepository,
  });

  static int clampPage(int? page) => (page ?? 1).clamp(1, totalPagesCount);

  @override
  State<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends State<QuranPage> with WidgetsBindingObserver {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final GlobalKey _tourIndexBarKey = GlobalKey();
  final GlobalKey _tourMenuKey = GlobalKey();
  final GlobalKey _tourBookmarkKey = GlobalKey();
  final GlobalKey _tourMushafBodyKey = GlobalKey();
  OverlayEntry? _tourOverlayEntry;
  late int _currentPage;
  late final PageController _pageController;
  late final MushafObservationController _controller;
  late final BookmarkRepository _bookmarkRepository;
  Set<int> _bookmarkedPages = const {};
  AppThemeController? _themeController;
  bool _isRouteCurrent = true;
  bool _isAppResumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycleState = WidgetsBinding.instance.lifecycleState;
    _isAppResumed =
        lifecycleState == null || lifecycleState == AppLifecycleState.resumed;
    _currentPage = QuranPage.clampPage(widget.initialPageNumber);
    _pageController = PageController(initialPage: _currentPage - 1);
    _controller = MushafObservationController(
      repository: widget.observationRepository,
    );
    _bookmarkRepository =
        widget.bookmarkRepository ?? BookmarkRepository.instance;
    _controller.loadPreferences();
    _controller.preloadAround(_currentPage);
    _loadBookmarks();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AppUpdateChecker.checkInBackground(context);
        _maybeStartTour();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _themeController = AppThemeController.maybeOf(context);
    _isRouteCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    _syncWakelock();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppResumed = state == AppLifecycleState.resumed;
    _syncWakelock();
  }

  void _syncWakelock() {
    final keepScreenOn = _themeController?.keepScreenOn ?? true;
    ReadingWakelock.setEnabled(
      keepScreenOn && _isRouteCurrent && _isAppResumed,
    );
  }

  Future<void> _loadBookmarks() async {
    final pages = await _bookmarkRepository.getAllPageNumbers();
    if (!mounted) return;
    setState(() => _bookmarkedPages = pages);
  }

  Future<void> _toggleCurrentPageBookmark() async {
    final page = _currentPage;
    final added = await _bookmarkRepository.toggle(page);
    if (!mounted) return;
    setState(() {
      final updated = Set<int>.from(_bookmarkedPages);
      if (added) {
        updated.add(page);
      } else {
        updated.remove(page);
      }
      _bookmarkedPages = updated;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ReadingWakelock.setEnabled(false);
    if (_tourOverlayEntry?.mounted ?? false) {
      _tourOverlayEntry?.remove();
    }
    _tourOverlayEntry = null;
    _controller.dispose();
    _pageController.dispose();
    super.dispose();
  }

  ({int surah, int juz, int rubInJuz, int rubId}) _currentMeta() {
    final meta = pageMeta(_currentPage);
    return (
      surah: meta.startSurah,
      juz: meta.rubJuzId,
      rubInJuz: meta.rubInJuz,
      rubId: meta.rubId,
    );
  }

  Future<void> _pushAndJumpIfSelected(
    Widget page, {
    bool reloadCache = false,
  }) async {
    final targetPage = await Navigator.of(context)
        .push<int>(MaterialPageRoute(builder: (_) => page));
    if (!mounted) return;
    if (reloadCache) {
      _controller.clearCacheAndReload(_currentPage);
    }
    if (targetPage != null && targetPage != _currentPage) {
      _pageController.jumpToPage(QuranPage.clampPage(targetPage) - 1);
    }
  }

  Future<void> _openObservations() =>
      _pushAndJumpIfSelected(const ObservationsPage(), reloadCache: true);

  Future<void> _openBookmarks() async {
    await _pushAndJumpIfSelected(
      BookmarksPage(repository: _bookmarkRepository),
    );
    await _loadBookmarks();
  }

  Future<void> _openMutashabihat() async {
    final result = await Navigator.of(context)
        .push<({int pageNumber, int surah, int verse})>(
          MaterialPageRoute(builder: (_) => const MutashabihatListPage()),
        );
    if (!mounted || result == null) return;
    await _jumpAndOpenAyahSheet(
      pageNumber: result.pageNumber,
      surah: result.surah,
      verse: result.verse,
      initialTabIndex: 2,
    );
  }

  Future<void> _openTadabbur() async {
    final result = await Navigator.of(context)
        .push<({int pageNumber, int surah, int verse})>(
          MaterialPageRoute(builder: (_) => const TadabburListPage()),
        );
    if (!mounted || result == null) return;
    await _jumpAndOpenAyahSheet(
      pageNumber: result.pageNumber,
      surah: result.surah,
      verse: result.verse,
      initialTabIndex: 3,
    );
  }

  Future<void> _jumpAndOpenAyahSheet({
    required int pageNumber,
    required int surah,
    required int verse,
    required int initialTabIndex,
  }) async {
    var current = (pageNumber: pageNumber, surah: surah, verse: verse);
    var tabIndex = initialTabIndex;

    while (mounted) {
      final targetPage = QuranPage.clampPage(current.pageNumber);
      if (targetPage != _currentPage) {
        _pageController.jumpToPage(targetPage - 1);
      }
      await _controller.loadPage(targetPage);
      if (!mounted) return;

      final obsNotifier = ValueNotifier(
        _controller.observationsForPage(targetPage),
      );
      void syncObs() {
        obsNotifier.value = _controller.observationsForPage(targetPage);
      }

      _controller.addListener(syncObs);
      ({int pageNumber, int surah, int verse})? next;
      try {
        next = await showAyahDetailSheet(
          context: context,
          pageNumber: targetPage,
          surah: current.surah,
          verse: current.verse,
          initialTabIndex: tabIndex,
          observationsListenable: obsNotifier,
          onUpdateObservation: _controller.updateObservation,
          onDeleteObservation: _controller.deleteObservation,
        );
      } finally {
        _controller.removeListener(syncObs);
        obsNotifier.dispose();
      }
      if (next == null) break;
      current = next;
      tabIndex = 2;
    }
  }

  Future<void> _openFlashcards() =>
      _pushAndJumpIfSelected(const FlashcardsPage(), reloadCache: true);

  Future<void> _startOrOpenSession() async {
    final active = _controller.activeSession;
    if (active != null) {
      await _openActiveSessionSummary();
      return;
    }
    final meta = _currentMeta();
    final result = await showStartSessionSheet(
      context: context,
      currentSurah: meta.surah,
    );
    if (!mounted || result == null) return;
    await _controller.startSession(
      name: result.name,
      mode: result.mode,
      startSurah: result.startSurah,
      endSurah: result.endSurah,
    );
  }

  void _revealNextAyah() {
    final revealed = _controller.revealNextAyahForPage(_currentPage);
    if (!revealed && _currentPage < totalPagesCount) {
      _pageController.jumpToPage(_currentPage);
    }
  }

  Future<void> _openActiveSessionSummary() async {
    final active = _controller.activeSession;
    if (active == null) return;
    final action = await showSessionSummarySheet(
      context: context,
      session: active,
      filterToActiveSession: _controller.filterToActiveSession,
      onToggleFilterToSession: _controller.setFilterToActiveSession,
      onChangeMode: _controller.setActiveSessionMode,
      onJumpToPage: (page) {
        final target = QuranPage.clampPage(page);
        if (target != _currentPage) {
          _pageController.jumpToPage(target - 1);
        }
      },
    );
    if (!mounted) return;
    if (action == 'ended') {
      await _controller.endActiveSession();
    } else if (action == 'edit') {
      final result = await showEditSessionSheet(
        context: context,
        session: active,
      );
      if (mounted && result != null) {
        await _controller.updateActiveSession(
          name: result.name,
          mode: result.mode,
          startSurah: result.startSurah,
          endSurah: result.endSurah,
        );
      }
    } else if (action == 'flashcards') {
      await _pushAndJumpIfSelected(
        FlashcardsPage(
          sessionId: active.id,
          sessionName: active.name,
        ),
        reloadCache: true,
      );
    }
  }

  Future<void> _openSessionsHistory() async {
    await _pushAndJumpIfSelected(
      const SessionsHistoryPage(),
      reloadCache: true,
    );
    await _controller.loadActiveSession();
  }

  Future<void> _openAnalytics() =>
      _pushAndJumpIfSelected(const AnalyticsPage());

  Future<void> _maybeStartTour() async {
    if (WidgetsBinding.instance is! WidgetsFlutterBinding) return;
    final completed = await MushafProductTour.hasCompleted();
    if (!mounted || completed) return;
    _startTour();
  }

  void _startTour() {
    if (!mounted) return;
    if (_tourOverlayEntry?.mounted ?? false) {
      _tourOverlayEntry?.remove();
      _tourOverlayEntry = null;
    }
    _tourOverlayEntry = MushafProductTour.show(
      context: context,
      onComplete: () => _tourOverlayEntry = null,
      steps: [
        TourStep(
          targetKey: _tourIndexBarKey,
          icon: Icons.menu_book_outlined,
          title: 'الفهرس والانتقال السريع',
          description:
              'اضغط على اسم السورة أو رقم الصفحة أو الجزء لفتح الفهرس، البحث في الآيات، والانتقال السريع.',
          highlightPadding:
              const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          highlightRadius: 10,
        ),
        TourStep(
          targetKey: _tourMenuKey,
          icon: Icons.menu_rounded,
          title: 'القائمة والأدوات',
          description:
              'من هنا يمكنك الوصول إلى الفهرس، جلسات المراجعة، مواضع الإحكام، المتشابهات، التدبر، والإحصائيات.',
          highlightPadding: const EdgeInsets.all(6),
          highlightRadius: 10,
        ),
        TourStep(
          targetKey: _tourBookmarkKey,
          icon: Icons.bookmark_outline_rounded,
          title: 'العلامات المرجعية والصفحة',
          description:
              'يعرض رقم الصفحة داخل الجزء وموضعها في المصحف، واضغط عليه لحفظ الصفحة في العلامات المرجعية.',
          highlightPadding: const EdgeInsets.all(6),
          highlightRadius: 10,
        ),
        TourStep(
          targetKey: _tourMushafBodyKey,
          icon: Icons.touch_app_outlined,
          title: 'التفاعل مع الآية',
          description:
              'اضغط على أي آية لعرض التفسير، المتشابهات، التدبر، ومواضع الإحكام المرتبطة بها.',
          highlightCenterRegion: true,
          highlightRadius: 16,
        ),
        TourStep(
          targetKey: _tourMushafBodyKey,
          icon: Icons.gesture_rounded,
          title: 'تسجيل موضع إحكام',
          description:
              'اضغط مطولاً واسحب على الكلمات لتحديد موضع إحكام وتسجيل ملاحظتك لمتابعتها في المراجعة.',
          highlightCenterRegion: true,
          highlightRadius: 16,
        ),
      ],
    );
  }

  Future<void> _openAbout() =>
      Navigator.of(context)
          .push<void>(MaterialPageRoute(builder: (_) => const AboutPage()));

  Future<void> _openSettings() => Navigator.of(context)
      .push<void>(MaterialPageRoute(builder: (_) => const SettingsPage()));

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
          currentRub: meta.rubId,
        ),
      ),
    );
    if (!mounted) return;
    if (targetPage != null && targetPage != _currentPage) {
      _pageController.jumpToPage(QuranPage.clampPage(targetPage) - 1);
    } else {
      await _controller.loadPage(_currentPage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final meta = _currentMeta();
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: palette.paperBg,
          drawerEdgeDragWidth: 0,
          drawer: MushafSettingsDrawer(
            displayMode: _controller.displayMode,
            onChangedDisplayMode: _controller.setDisplayMode,
            visibleMarkerTypes: _controller.visibleMarkerTypes,
            onToggleMarkerType: _controller.toggleMarkerType,
            showGharib: _controller.showGharib,
            onToggleGharib: _controller.toggleGharib,
            onOpenSettings: _openSettings,
            onStartOrOpenSession: _startOrOpenSession,
            onOpenSessionsHistory: _openSessionsHistory,
            hasActiveSession: _controller.activeSession != null,
            activeSessionName: _controller.activeSession?.name,
            onOpenIndex: () => _openIndex(0),
            onOpenReviewList: _openObservations,
            onOpenBookmarks: _openBookmarks,
            onOpenMutashabihat: _openMutashabihat,
            onOpenTadabbur: _openTadabbur,
            onOpenAnalytics: _openAnalytics,
            onOpenFlashcards: _openFlashcards,
            onOpenAbout: _openAbout,
            onStartTour: _startTour,
          ),
          body: SafeArea(
            child: Column(
              children: [
                MushafTopHud(
                  pageNumber: _currentPage,
                  surahLabel:
                      '${convertToArabicNumber('${meta.surah}')} ${getSurahNameArabic(meta.surah)}',
                  pageLabel: convertToArabicNumber('$_currentPage'),
                  juzLabel:
                      'الجزء ${convertToArabicNumber('${meta.juz}')} (${convertToArabicNumber('8')}/${convertToArabicNumber('${meta.rubInJuz}')})',
                  isBookmarked: _bookmarkedPages.contains(_currentPage),
                  hasActiveSession: _controller.activeSession != null,
                  activeSessionCount: _controller.activeSessionObservationCount,
                  onOpenSettings: () => _scaffoldKey.currentState?.openDrawer(),
                  onToggleBookmark: _toggleCurrentPageBookmark,
                  onTapSessionPill: _openActiveSessionSummary,
                  onOpenIndex: _openIndex,
                  menuButtonKey: _tourMenuKey,
                  indexBarKey: _tourIndexBarKey,
                  bookmarkButtonKey: _tourBookmarkKey,
                ),
                Expanded(
                  key: _tourMushafBodyKey,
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
                        child: PageView.builder(
                          controller: _pageController,
                          itemCount: totalPagesCount,
                          onPageChanged: (index) {
                            final page = index + 1;
                            setState(() => _currentPage = page);
                            _controller.saveLastPage(page);
                            _controller.preloadAround(page);
                          },
                          itemBuilder: (context, index) {
                            final page = index + 1;
                            final qcfTheme = _buildQcfTheme(
                              context: context,
                              palette: palette,
                              verseHeight: verseHeight,
                            );
                            return MushafPage(
                              pageNumber: page,
                              sp: 1.sp,
                              h: 1.h,
                              theme: qcfTheme,
                              observations: _controller.observationsForPage(
                                page,
                              ),
                              displayMode: _controller.displayMode,
                              showGharib: _controller.showGharib,
                              maskUnrevealedAyahs: _controller.isSelfTestActive,
                              revealedGlobalAyahs:
                                  _controller.revealedGlobalAyahs,
                              onCreateObservation: (a, b, type, note) =>
                                  _controller.createObservation(
                                    page,
                                    a,
                                    b,
                                    type,
                                    note,
                                  ),
                              onUpdateObservation:
                                  _controller.updateObservation,
                              onDeleteObservation:
                                  _controller.deleteObservation,
                              onIncrementRepeat:
                                  _controller.incrementRepeatCount,
                              onSetMastered: _controller.setMastered,
                              onFindOverlappingObservation: (a, b) =>
                                  _controller.findOverlappingObservation(
                                    page,
                                    a,
                                    b,
                                  ),
                              onSelectAyahTarget: (target) =>
                                  _jumpAndOpenAyahSheet(
                                    pageNumber: target.pageNumber,
                                    surah: target.surah,
                                    verse: target.verse,
                                    initialTabIndex: 2,
                                  ),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
                if (_controller.isSelfTestActive)
                  _SelfTestControlBar(
                    onRevealNextAyah: _revealNextAyah,
                    onHidePage: () => _controller.hidePageAyahs(_currentPage),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  QcfThemeData _buildQcfTheme({
    required BuildContext context,
    required AppPalette palette,
    required double verseHeight,
  }) {
    final frameFilter = palette.headerFrameFilter;
    return QcfThemeData(
      verseHeight: verseHeight,
      verseTextColor: palette.verseTextColor,
      verseNumberColor: palette.verseNumberColor,
      basmalaColor: palette.verseTextColor,
      headerTextColor: palette.ink,
      pageBackgroundColor: palette.paperBg,
      customHeaderBuilder: frameFilter == null
          ? null
          : (surahNumber) => _ThemedSurahHeader(
                surahNumber: surahNumber,
                frameFilter: frameFilter,
                textColor: palette.ink,
              ),
    );
  }
}

class _SelfTestControlBar extends StatelessWidget {
  final VoidCallback onRevealNextAyah;
  final VoidCallback onHidePage;

  const _SelfTestControlBar({
    required this.onRevealNextAyah,
    required this.onHidePage,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      decoration: BoxDecoration(
        color: palette.paperBg,
        border: Border(top: BorderSide(color: palette.borderSubtle)),
      ),
      child: Row(
        children: [
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: palette.ink,
              side: BorderSide(color: palette.borderSubtle),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.visibility_off_outlined, size: 18),
            label: const Text(
              'إخفاء الصفحة',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            onPressed: onHidePage,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: palette.accentGreen,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.visibility_outlined, size: 19),
              label: const Text(
                'الآية التالية',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              onPressed: onRevealNextAyah,
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemedSurahHeader extends StatelessWidget {
  final int surahNumber;
  final ColorFilter frameFilter;
  final Color textColor;

  const _ThemedSurahHeader({
    required this.surahNumber,
    required this.frameFilter,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final isPortrait =
        MediaQuery.of(context).orientation == Orientation.portrait;
    final isLarge = getScreenType(context) == ScreenType.large;
    final screenWidth = MediaQuery.of(context).size.width;
    return SizedBox(
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ColorFiltered(
            colorFilter: frameFilter,
            child: Image(
              image: const AssetImage(
                'assets/mainframe.png',
                package: 'qcf_quran',
              ),
              width: isPortrait
                  ? (isLarge ? 250.0 : 372.0)
                  : screenWidth * 0.8,
            ),
          ),
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              text: 'surah${surahNumber.toString().padLeft(3, '0')}',
              style: TextStyle(
                fontFamily: SurahFontHelper.fontFamily,
                package: 'qcf_quran',
                fontSize: isPortrait
                    ? (isLarge ? 16.0 : 29.0)
                    : screenWidth * 0.05,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
