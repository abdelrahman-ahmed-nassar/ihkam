import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/accounts/account_controller.dart';
import '../../../core/quran/qcf_text_helper.dart';
import '../../../core/quran/quran_metadata.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_controller.dart';
import '../../../core/update/app_update_checker.dart';
import '../../../core/utils/reading_wakelock.dart';
import '../../accounts/widgets/accounts_sheet.dart';
import '../../memorization/data/observation_repository.dart';
import '../../memorization/pages/analytics_page.dart';
import '../../memorization/pages/flashcards_page.dart';
import '../../memorization/pages/observations_page.dart';
import '../../memorization/pages/sessions_history_page.dart';
import '../../memorization/widgets/session_sheets.dart';
import '../controllers/mushaf_observation_controller.dart';
import '../data/bookmark_repository.dart';
import '../models/word_selection_mode.dart';
import '../widgets/ayah_detail_sheet.dart';
import '../widgets/index_sheet/quran_index_sheet.dart';
import '../widgets/mushaf_page.dart';
import '../widgets/mushaf_product_tour.dart';
import '../widgets/mushaf_settings_drawer.dart';
import '../widgets/mushaf_top_hud.dart';
import '../widgets/page_topics_sheet.dart';
import '../widgets/self_test_control_bar.dart';
import '../widgets/themed_surah_header.dart';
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
  // Adds an inter-page swipe gutter without shrinking the page width at rest.
  static const double _pageViewportFraction = 1.20;

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final GlobalKey _tourIndexBarKey = GlobalKey();
  final GlobalKey _tourMenuKey = GlobalKey();
  final GlobalKey _tourBookmarkKey = GlobalKey();
  final GlobalKey _tourMushafBodyKey = GlobalKey();
  final Map<int, GlobalKey<MushafPageState>> _mushafPageKeys = {};
  OverlayEntry? _tourOverlayEntry;
  late final ValueNotifier<int> _currentPageNotifier;
  late final PageController _pageController;
  late final MushafObservationController _controller;
  late final BookmarkRepository _bookmarkRepository;
  bool _hasActiveSelection = false;
  final ValueNotifier<Set<int>> _bookmarkedPagesNotifier =
      ValueNotifier(const {});
  final ValueNotifier<({int pageNumber, int surah, int verse, int token})?>
      _highlightedAyahNotifier = ValueNotifier(null);
  int _highlightToken = 0;
  AppThemeController? _themeController;
  QcfThemeData? _cachedQcfTheme;
  AppPalette? _cachedQcfPalette;
  double? _cachedVerseHeight;
  double? _cachedHeaderWidth;
  bool _isRouteCurrent = true;
  bool _isAppResumed = true;
  bool _isPageScrolling = false;
  int? _pendingSettledPage;

  int get _currentPage => _currentPageNotifier.value;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycleState = WidgetsBinding.instance.lifecycleState;
    _isAppResumed =
        lifecycleState == null || lifecycleState == AppLifecycleState.resumed;
    final initialPage = QuranPage.clampPage(widget.initialPageNumber);
    _currentPageNotifier = ValueNotifier(initialPage);
    _pageController = PageController(
      initialPage: initialPage - 1,
      viewportFraction: _pageViewportFraction,
    );
    _controller = MushafObservationController(
      repository: widget.observationRepository,
    );
    _bookmarkRepository =
        widget.bookmarkRepository ?? BookmarkRepository.instance;
    _controller.loadPreferences();
    _controller.preloadAround(initialPage);
    _loadBookmarks();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AppUpdateChecker.checkInBackground(context);
        _maybeStartTour();
      }
    });
  }

  void _flushSettledPageWork() {
    final settledPage = _pendingSettledPage;
    if (settledPage == null) return;
    _pendingSettledPage = null;
    _currentPageNotifier.value = settledPage;
    _controller.saveLastPage(settledPage);
    _controller.preloadAround(settledPage);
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
    ReadingWakelock.setEnabledFor(
      this,
      keepScreenOn && _isRouteCurrent && _isAppResumed,
    );
  }

  Future<void> _loadBookmarks() async {
    final pages = await _bookmarkRepository.getAllPageNumbers();
    if (!mounted) return;
    _bookmarkedPagesNotifier.value = pages;
  }

  Future<void> _toggleCurrentPageBookmark() async {
    final page = _currentPage;
    final added = await _bookmarkRepository.toggle(page);
    if (!mounted) return;
    final updated = Set<int>.from(_bookmarkedPagesNotifier.value);
    if (added) {
      updated.add(page);
    } else {
      updated.remove(page);
    }
    _bookmarkedPagesNotifier.value = updated;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ReadingWakelock.setEnabledFor(this, false);
    if (_tourOverlayEntry?.mounted ?? false) {
      _tourOverlayEntry?.remove();
    }
    _tourOverlayEntry = null;
    _currentPageNotifier.dispose();
    _bookmarkedPagesNotifier.dispose();
    _highlightedAyahNotifier.dispose();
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

  void _jumpToPage(int pageNumber) {
    final targetPage = QuranPage.clampPage(pageNumber);
    if (targetPage != _currentPage) {
      _pageController.jumpToPage(targetPage - 1);
    }
  }

  void _jumpToAyahTarget(
    ({int pageNumber, int surah, int verse}) target,
  ) {
    final targetPage = QuranPage.clampPage(target.pageNumber);
    _highlightedAyahNotifier.value = (
      pageNumber: targetPage,
      surah: target.surah,
      verse: target.verse,
      token: ++_highlightToken,
    );
    _jumpToPage(targetPage);
  }

  Future<void> _jumpAndOpenAyahSheet({
    required int pageNumber,
    required int surah,
    required int verse,
    required int initialTabIndex,
  }) async {
    final targetPage = QuranPage.clampPage(pageNumber);
    _jumpToPage(targetPage);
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
        surah: surah,
        verse: verse,
        initialTabIndex: initialTabIndex,
        observationsListenable: obsNotifier,
        onUpdateObservation: _controller.updateObservation,
        onDeleteObservation: _controller.deleteObservation,
      );
    } finally {
      _controller.removeListener(syncObs);
      obsNotifier.dispose();
    }
    if (!mounted || next == null) return;
    _jumpToAyahTarget(next);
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
    final selectionMode =
        _themeController?.wordSelectionMode ?? WordSelectionMode.tapHandles;
    _tourOverlayEntry = MushafProductTour.show(
      context: context,
      onComplete: () => _tourOverlayEntry = null,
      steps: MushafProductTour.buildQuranPageSteps(
        indexBarKey: _tourIndexBarKey,
        menuKey: _tourMenuKey,
        bookmarkKey: _tourBookmarkKey,
        mushafBodyKey: _tourMushafBodyKey,
        selectionMode: selectionMode,
        ayahNumberRectResolver: () =>
            _currentMushafPageState()?.findTourAyahNumberGlobalRect(),
        wordPhraseRectResolver: () =>
            _currentMushafPageState()?.findTourWordPhraseGlobalRect(),
      ),
    );
  }

  GlobalKey<MushafPageState> _keyForPage(int page) =>
      _mushafPageKeys.putIfAbsent(page, GlobalKey<MushafPageState>.new);

  MushafPageState? _currentMushafPageState() =>
      _mushafPageKeys[_currentPage]?.currentState;

  Future<void> _openAbout() =>
      Navigator.of(context)
          .push<void>(MaterialPageRoute(builder: (_) => const AboutPage()));

  Future<void> _openSettings() async {
    await _controller.saveLastPage(_currentPage);
    if (!mounted) return;
    await Navigator.of(context)
        .push<void>(MaterialPageRoute(builder: (_) => const SettingsPage()));
  }

  Future<void> _openAccounts() async {
    final accountController = AccountController.read(context);
    if (accountController == null) return;
    await _controller.saveLastPage(_currentPage);
    if (!mounted) return;
    await showAccountsSheet(
      context: context,
      controller: accountController,
    );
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

  Future<void> _openPageTopicsSheet() async {
    final target = await showPageTopicsSheet(
      context: context,
      pageNumber: _currentPage,
    );
    if (!mounted || target == null) return;
    _highlightedAyahNotifier.value = (
      pageNumber: _currentPage,
      surah: target.surah,
      verse: target.verse,
      token: ++_highlightToken,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final selectionMode =
        _themeController?.wordSelectionMode ?? WordSelectionMode.tapHandles;
    final lockPageSwipe =
        selectionMode == WordSelectionMode.tapHandles && _hasActiveSelection;
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: palette.paperBg,
      drawerEdgeDragWidth: 0,
      drawer: Builder(
        builder: (drawerContext) {
          final accountController = AccountController.maybeOf(drawerContext);
          return ListenableBuilder(
            listenable: _controller,
            builder: (context, _) => MushafSettingsDrawer(
              displayMode: _controller.effectiveDisplayMode,
              onChangedDisplayMode: _controller.setDisplayMode,
              visibleMarkerTypes: _controller.visibleMarkerTypes,
              onToggleMarkerType: _controller.toggleMarkerType,
              showGharib: _controller.showGharib,
              onToggleGharib: _controller.toggleGharib,
              showTopics: _controller.showTopics,
              onToggleTopics: _controller.toggleTopics,
              onOpenTopicsSheet: _openPageTopicsSheet,
              activeAccount: accountController?.activeAccount,
              onOpenAccounts: accountController == null ? null : _openAccounts,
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
          );
        },
      ),
      body: SafeArea(
        child: Column(
          children: [
            RepaintBoundary(
              child: ListenableBuilder(
                listenable: Listenable.merge([
                  _currentPageNotifier,
                  _bookmarkedPagesNotifier,
                  _controller,
                ]),
                builder: (context, _) {
                  final page = _currentPage;
                  final meta = _currentMeta();
                  return MushafTopHud(
                    pageNumber: page,
                    surahLabel:
                        '${convertToArabicNumber('${meta.surah}')} ${getSurahNameArabic(meta.surah)}',
                    pageLabel: convertToArabicNumber('$page'),
                    juzLabel:
                        'الجزء ${convertToArabicNumber('${meta.juz}')} (${convertToArabicNumber('8')}/${convertToArabicNumber('${meta.rubInJuz}')})',
                    isBookmarked: _bookmarkedPagesNotifier.value.contains(page),
                    hasActiveSession: _controller.activeSession != null,
                    activeSessionCount: _controller.activeSessionObservationCount,
                    showTopics: _controller.showTopics,
                    onOpenSettings: () => _scaffoldKey.currentState?.openDrawer(),
                    onToggleBookmark: _toggleCurrentPageBookmark,
                    onTapSessionPill: _openActiveSessionSummary,
                    onOpenTopicsSheet: _openPageTopicsSheet,
                    onOpenIndex: _openIndex,
                    menuButtonKey: _tourMenuKey,
                    indexBarKey: _tourIndexBarKey,
                    bookmarkButtonKey: _tourBookmarkKey,
                  );
                },
              ),
            ),
            Expanded(
              key: _tourMushafBodyKey,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final mq = MediaQuery.of(context);
                  final isPortrait =
                      constraints.maxHeight >= constraints.maxWidth;
                  final horizontalPadding =
                      (constraints.maxWidth * 0.022).clamp(6.0, 16.0);
                  final contentWidth =
                      (constraints.maxWidth - horizontalPadding * 2)
                          .clamp(120.0, double.infinity);
                  // Baseline matches qcf_quran's 392.73 dp design width; MushafPage
                  // further auto-fits any denser line against contentWidth.
                  final widthScale = contentWidth / 392.72727272727275;
                  final double sp;
                  if (!isPortrait || constraints.maxWidth < 600.0) {
                    sp = widthScale.clamp(0.60, 1.0);
                  } else {
                    final heightCap = (constraints.maxHeight * 0.97) /
                        (15.0 * qcfBaseFontSize * 1.85);
                    sp = (widthScale < heightCap ? widthScale : heightCap)
                        .clamp(0.60, 1.65);
                  }
                  final verseHeight = ((constraints.maxHeight * 0.97) /
                          (15.0 * qcfBaseFontSize * sp))
                      .clamp(1.2, 2.35);
                  final maxHeaderWidth = (contentWidth * 0.96).toDouble();
                  final headerTextScale =
                      isPortrait ? sp : (18.0 / qcfBaseFontSize) * sp;
                  final double headerWidth = (372.0 * headerTextScale)
                      .clamp(math.min(160.0, maxHeaderWidth), maxHeaderWidth)
                      .toDouble();
                  final qcfTheme = _getOrBuildQcfTheme(
                    palette: palette,
                    verseHeight: verseHeight,
                    headerWidth: headerWidth,
                  );
                  return MediaQuery(
                    data: mq.copyWith(
                      size: constraints.biggest,
                      padding: EdgeInsets.zero,
                    ),
                    child: NotificationListener<ScrollNotification>(
                      onNotification: (notification) {
                        if (notification.depth != 0) return false;
                        if (notification is ScrollStartNotification) {
                          _isPageScrolling = true;
                        } else if (notification is ScrollEndNotification) {
                          _isPageScrolling = false;
                          _flushSettledPageWork();
                        }
                        return false;
                      },
                      child: PageView.builder(
                        controller: _pageController,
                        physics: lockPageSwipe
                            ? const NeverScrollableScrollPhysics()
                            : const _CrispPageScrollPhysics(),
                        itemCount: totalPagesCount,
                        onPageChanged: (index) {
                          final page = index + 1;
                          if (_hasActiveSelection) {
                            setState(() => _hasActiveSelection = false);
                          }
                          final currentHighlight =
                              _highlightedAyahNotifier.value;
                          if (currentHighlight != null &&
                              currentHighlight.pageNumber != page) {
                            _highlightedAyahNotifier.value = null;
                          }
                          _pendingSettledPage = page;
                          if (!_isPageScrolling) {
                            _flushSettledPageWork();
                          }
                        },
                        itemBuilder: (context, index) {
                        final page = index + 1;
                        final swipeGap =
                            constraints.maxWidth * (_pageViewportFraction - 1.0);
                        return Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: swipeGap / 2,
                          ),
                          child: ListenableBuilder(
                            listenable: _controller.pageListenable(page),
                            builder: (context, _) {
                              return MushafPage(
                                key: _keyForPage(page),
                                pageNumber: page,
                                sp: sp,
                                h: 1.0,
                                horizontalPadding: horizontalPadding,
                                theme: qcfTheme,
                                observations:
                                    _controller.observationsForPage(page),
                                displayMode: _controller.effectiveDisplayMode,
                                selectionMode: selectionMode,
                                showGharib: _controller.showGharib,
                                showTopics: _controller.showTopics,
                                maskUnrevealedAyahs:
                                    _controller.isSelfTestActive,
                                revealedGlobalAyahs:
                                    _controller.revealedGlobalAyahs,
                                highlightedAyahListenable:
                                    _highlightedAyahNotifier,
                                onAyahHighlightCompleted: (token) {
                                  if (_highlightedAyahNotifier.value?.token ==
                                      token) {
                                    _highlightedAyahNotifier.value = null;
                                  }
                                },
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
                                onSelectAyahTarget: _jumpToAyahTarget,
                                onSelectionActiveChanged: (active) {
                                  if (_hasActiveSelection == active ||
                                      !mounted) {
                                    return;
                                  }
                                  setState(() => _hasActiveSelection = active);
                                },
                              );
                            },
                          ),
                        );
                      },
                    ),
                    ),
                  );
                },
              ),
            ),
            ListenableBuilder(
              listenable: _controller,
              builder: (context, _) {
                if (!_controller.isSelfTestActive) {
                  return const SizedBox.shrink();
                }
                return SelfTestControlBar(
                  onRevealNextAyah: _revealNextAyah,
                  onHidePage: () => _controller.hidePageAyahs(_currentPage),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  QcfThemeData _getOrBuildQcfTheme({
    required AppPalette palette,
    required double verseHeight,
    required double headerWidth,
  }) {
    if (_cachedQcfTheme != null &&
        _cachedQcfPalette == palette &&
        _cachedVerseHeight == verseHeight &&
        _cachedHeaderWidth == headerWidth) {
      return _cachedQcfTheme!;
    }
    final frameTint = palette.headerFrameTint;
    final frameFilter = palette.headerFrameFilter;
    final built = QcfThemeData(
      verseHeight: verseHeight,
      verseTextColor: palette.verseTextColor,
      verseNumberColor: palette.verseNumberColor,
      basmalaColor: palette.verseTextColor,
      headerTextColor: palette.ink,
      pageBackgroundColor: palette.paperBg,
      basmalaFontSizeLarge: 24.0,
      customHeaderBuilder: (surahNumber) => ThemedSurahHeader(
        surahNumber: surahNumber,
        frameWidth: headerWidth,
        frameTint: frameTint,
        frameFilter: frameFilter,
        textColor: palette.ink,
      ),
    );
    _cachedQcfPalette = palette;
    _cachedVerseHeight = verseHeight;
    _cachedHeaderWidth = headerWidth;
    _cachedQcfTheme = built;
    return built;
  }
}

class _CrispPageScrollPhysics extends PageScrollPhysics {
  const _CrispPageScrollPhysics({super.parent});

  static final SpringDescription _crispSpring =
      SpringDescription.withDampingRatio(
    mass: 0.5,
    stiffness: 220.0,
    ratio: 1.05,
  );

  @override
  _CrispPageScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _CrispPageScrollPhysics(parent: buildParent(ancestor));
  }

  @override
  SpringDescription get spring => _crispSpring;
}
