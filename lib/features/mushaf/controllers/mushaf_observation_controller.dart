import 'package:flutter/foundation.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../memorization/data/observation_repository.dart';
import '../../memorization/data/session_repository.dart';
import '../../memorization/models/memorization_observation.dart';
import '../../memorization/models/observation_display_mode.dart';
import '../../memorization/models/review_session.dart';
import '../data/topics_repository.dart';
import 'mushaf_preferences_store.dart';
import 'self_test_reveal_state.dart';

/// Coordinates Mushaf page observation caching, preloading, CRUD operations,
/// active review sessions, and marker visibility / last-page preferences.
class MushafObservationController extends ChangeNotifier {
  static const lastPageKey = MushafPreferencesStore.lastPageKey;
  static const showMarkersKey = MushafPreferencesStore.showMarkersKey;
  static const displayModeKey = MushafPreferencesStore.displayModeKey;
  static const visibleMarkerTypesKey =
      MushafPreferencesStore.visibleMarkerTypesKey;
  static const showGharibKey = MushafPreferencesStore.showGharibKey;
  static const showTopicsKey = MushafPreferencesStore.showTopicsKey;

  final ObservationRepository _repository;
  final SessionRepository _sessionRepository;
  final MushafPreferencesStore _preferencesStore;
  final TopicsRepository _topicsRepository;
  final SelfTestRevealState _selfTestState;

  final Map<int, List<MemorizationObservation>> _observationsByPage = {};
  final Map<int, List<MemorizationObservation>> _filteredByPage = {};
  final Map<int, ValueNotifier<int>> _pageNotifiers = {};
  final Set<int> _loadingPages = {};

  ObservationDisplayMode _displayMode = ObservationDisplayMode.textColor;
  Set<ObservationType> _visibleMarkerTypes =
      Set<ObservationType>.from(ObservationType.values);
  bool _showGharib = false;
  bool _showTopics = false;
  ReviewSession? _activeSession;
  Set<int> _activeSessionObservationIds = {};
  bool _filterToActiveSession = true;
  bool _disposed = false;

  MushafObservationController({
    ObservationRepository? repository,
    SessionRepository? sessionRepository,
    MushafPreferencesStore? preferencesStore,
    TopicsRepository? topicsRepository,
  })  : _repository = repository ?? ObservationRepository.instance,
        _sessionRepository = sessionRepository ?? SessionRepository.instance,
        _preferencesStore = preferencesStore ?? MushafPreferencesStore(),
        _topicsRepository = topicsRepository ?? TopicsRepository.instance,
        _selfTestState = SelfTestRevealState();

  ObservationDisplayMode get displayMode => _displayMode;

  /// Active presentation mode on the Mushaf page. When [_showTopics] is enabled,
  /// [ObservationDisplayMode.markers] and [ObservationDisplayMode.textColor] are
  /// coerced to [ObservationDisplayMode.underline] at runtime without altering
  /// the user's saved [displayMode].
  ObservationDisplayMode get effectiveDisplayMode {
    if (_showTopics &&
        (_displayMode == ObservationDisplayMode.markers ||
            _displayMode == ObservationDisplayMode.textColor)) {
      return ObservationDisplayMode.underline;
    }
    return _displayMode;
  }

  bool get showMarkers => _displayMode != ObservationDisplayMode.off;

  Set<ObservationType> get visibleMarkerTypes =>
      Set.unmodifiable(_visibleMarkerTypes);

  bool get showGharib => _showGharib;

  bool get showTopics => _showTopics;

  ReviewSession? get activeSession => _activeSession;

  int get activeSessionObservationCount => _activeSessionObservationIds.length;

  bool get filterToActiveSession => _filterToActiveSession;

  bool get isSelfTestActive => _activeSession?.mode == SessionMode.selfTest;

  Set<int> get revealedGlobalAyahs => _selfTestState.revealedGlobalAyahs;

  bool isAyahRevealed(int surah, int verse) {
    if (!isSelfTestActive) return true;
    return _selfTestState.isAyahRevealed(surah, verse);
  }

  /// Page-scoped listenable that notifies only when [page]'s visible
  /// observations, display settings, or revealed ayahs change.
  ValueListenable<int> pageListenable(int page) =>
      _pageNotifiers.putIfAbsent(page, () => ValueNotifier<int>(0));

  void _bumpPage(int page) {
    final notifier = _pageNotifiers[page];
    if (notifier != null) {
      notifier.value = notifier.value + 1;
    }
  }

  void _invalidateAllPages() {
    _filteredByPage.clear();
    for (final notifier in _pageNotifiers.values) {
      notifier.value = notifier.value + 1;
    }
  }

  void _invalidatePage(int page) {
    _filteredByPage.remove(page);
    _bumpPage(page);
  }

  void _setPageObservations(int page, List<MemorizationObservation> items) {
    _observationsByPage[page] = List<MemorizationObservation>.unmodifiable(
      items,
    );
    _invalidatePage(page);
    notifyListeners();
  }

  List<MemorizationObservation> observationsForPage(int page) {
    if (_displayMode == ObservationDisplayMode.off ||
        _visibleMarkerTypes.isEmpty) {
      return const [];
    }
    final cached = _filteredByPage[page];
    if (cached != null) return cached;

    final all = _observationsByPage[page];
    if (all == null || all.isEmpty) return const [];
    final restrictToSession =
        _activeSession != null && _filterToActiveSession;
    final filtered = all
        .where(
          (o) =>
              !o.isMastered &&
              _visibleMarkerTypes.contains(o.type) &&
              (!restrictToSession ||
                  _activeSessionObservationIds.contains(o.id)),
        )
        .toList(growable: false);
    final result = filtered.isEmpty
        ? const <MemorizationObservation>[]
        : List<MemorizationObservation>.unmodifiable(filtered);
    _filteredByPage[page] = result;
    return result;
  }

  /// Finds an observation on [page] overlapping `[start, end]` (including
  /// mastered observations), preferring an active observation if both exist.
  MemorizationObservation? findOverlappingObservation(
    int page,
    WordPosition start,
    WordPosition end,
  ) {
    final all = _observationsByPage[page];
    if (all == null || all.isEmpty) return null;
    final ordered = start <= end ? (start, end) : (end, start);
    MemorizationObservation? masteredMatch;
    for (final obs in all) {
      if (obs.start <= ordered.$2 && obs.end >= ordered.$1) {
        if (!obs.isMastered) return obs;
        masteredMatch ??= obs;
      }
    }
    return masteredMatch;
  }

  Future<void> loadPreferences() async {
    final loaded = await _preferencesStore.load();
    if (_disposed) return;
    var changed = false;

    if (loaded.displayMode != null && loaded.displayMode != _displayMode) {
      _displayMode = loaded.displayMode!;
      changed = true;
    }

    if (loaded.visibleMarkerTypes != null &&
        !MushafPreferencesStore.typesEqual(
          loaded.visibleMarkerTypes!,
          _visibleMarkerTypes,
        )) {
      _visibleMarkerTypes = loaded.visibleMarkerTypes!;
      changed = true;
    }

    if (loaded.showGharib != null && loaded.showGharib != _showGharib) {
      _showGharib = loaded.showGharib!;
      changed = true;
    }

    if (loaded.showTopics != null && loaded.showTopics != _showTopics) {
      _showTopics = loaded.showTopics!;
      changed = true;
    }

    if (_showTopics && !_topicsRepository.isLoaded) {
      _topicsRepository.ensureLoaded().then((_) {
        if (!_disposed && _showTopics) {
          _invalidateAllPages();
          notifyListeners();
        }
      });
    }

    if (changed) {
      _invalidateAllPages();
      notifyListeners();
    }
    await loadActiveSession();
  }

  Future<void> loadActiveSession() async {
    try {
      final session = await _sessionRepository.getActiveSession();
      if (_disposed) return;
      _activeSession = session;
      if (session != null) {
        _activeSessionObservationIds =
            await _sessionRepository.getObservationIdsForSession(session.id);
        _filterToActiveSession = true;
      } else {
        _activeSessionObservationIds = {};
        _filterToActiveSession = false;
      }
      if (!_disposed) {
        _invalidateAllPages();
        notifyListeners();
      }
    } catch (_) {
      // Ignore if DB is unavailable during isolated widget tests.
    }
  }

  Future<ReviewSession> startSession({
    required String name,
    SessionMode mode = SessionMode.partner,
    int? startSurah,
    int? endSurah,
  }) async {
    final session = await _sessionRepository.startSession(
      name: name,
      mode: mode,
      startSurah: startSurah,
      endSurah: endSurah,
    );
    if (!_disposed) {
      _activeSession = session;
      _activeSessionObservationIds = {};
      _selfTestState.reset();
      _filterToActiveSession = true;
      _invalidateAllPages();
      notifyListeners();
    }
    return session;
  }

  Future<void> setActiveSessionMode(SessionMode mode) async {
    final session = _activeSession;
    if (session == null || session.mode == mode) return;
    await _sessionRepository.updateSessionMode(session.id, mode);
    if (!_disposed) {
      _activeSession = session.copyWith(mode: mode);
      _invalidateAllPages();
      notifyListeners();
    }
  }

  Future<void> updateActiveSession({
    required String name,
    required SessionMode mode,
    int? startSurah,
    int? endSurah,
  }) async {
    final session = _activeSession;
    if (session == null) return;
    final trimmed = name.trim();
    final finalName = trimmed.isEmpty ? 'جلسة مراجعة' : trimmed;
    await _sessionRepository.updateSession(
      session.id,
      name: finalName,
      mode: mode,
      startSurah: startSurah,
      endSurah: endSurah,
    );
    if (!_disposed) {
      _activeSession = session.copyWith(
        name: finalName,
        mode: mode,
        startSurah: startSurah,
        clearStartSurah: startSurah == null,
        endSurah: endSurah ?? startSurah,
        clearEndSurah: startSurah == null && endSurah == null,
      );
      _invalidateAllPages();
      notifyListeners();
    }
  }

  /// Reveals the next hidden ayah on [pageNumber] and returns `true`, or
  /// returns `false` if all ayahs on [pageNumber] are already revealed.
  bool revealNextAyahForPage(int pageNumber) {
    final revealed = _selfTestState.revealNextForPage(pageNumber);
    if (revealed) {
      _bumpPage(pageNumber);
    }
    return revealed;
  }

  void hidePageAyahs(int pageNumber) {
    if (_selfTestState.hidePage(pageNumber)) {
      _bumpPage(pageNumber);
    }
  }

  Future<ReviewSession?> endActiveSession() async {
    final session = _activeSession;
    if (session == null) return null;
    await _sessionRepository.endSession(session.id);
    if (!_disposed) {
      _activeSession = null;
      _activeSessionObservationIds = {};
      _selfTestState.reset();
      _filterToActiveSession = false;
      _invalidateAllPages();
      notifyListeners();
    }
    return session;
  }

  void setFilterToActiveSession(bool value) {
    if (_filterToActiveSession == value) return;
    _filterToActiveSession = value;
    _invalidateAllPages();
    notifyListeners();
  }

  Future<void> setDisplayMode(ObservationDisplayMode mode) async {
    if (mode == _displayMode) return;
    _displayMode = mode;
    _invalidateAllPages();
    notifyListeners();
    await _preferencesStore.saveDisplayMode(mode);
  }

  Future<void> setShowMarkers(bool value) => setDisplayMode(
        value ? ObservationDisplayMode.markers : ObservationDisplayMode.off,
      );

  Future<void> toggleMarkerType(ObservationType type) async {
    final updated = Set<ObservationType>.from(_visibleMarkerTypes);
    if (!updated.remove(type)) {
      updated.add(type);
    }
    _visibleMarkerTypes = updated;
    _invalidateAllPages();
    notifyListeners();
    await _preferencesStore.saveVisibleMarkerTypes(updated);
  }

  Future<void> toggleGharib() async {
    _showGharib = !_showGharib;
    _invalidateAllPages();
    notifyListeners();
    await _preferencesStore.saveShowGharib(_showGharib);
  }

  Future<void> toggleTopics() async {
    _showTopics = !_showTopics;
    if (_showTopics && !_topicsRepository.isLoaded) {
      _topicsRepository.ensureLoaded().then((_) {
        if (!_disposed && _showTopics) {
          _invalidateAllPages();
          notifyListeners();
        }
      });
    }
    _invalidateAllPages();
    notifyListeners();
    await _preferencesStore.saveShowTopics(_showTopics);
  }

  Future<void> saveLastPage(int page) => _preferencesStore.saveLastPage(page);

  void preloadAround(int page) {
    if (!_observationsByPage.containsKey(page)) {
      loadPage(page);
    }
    if (page > 1 && !_observationsByPage.containsKey(page - 1)) {
      loadPage(page - 1);
    }
    if (page < totalPagesCount && !_observationsByPage.containsKey(page + 1)) {
      loadPage(page + 1);
    }
  }

  Future<void> loadPage(int page) async {
    if (_loadingPages.contains(page)) return;
    _loadingPages.add(page);
    try {
      final items = await _repository.getObservationsForPage(page);
      if (_disposed) return;
      final previous = _observationsByPage[page];
      if (items.isEmpty && (previous == null || previous.isEmpty)) {
        _observationsByPage[page] = const [];
        _filteredByPage[page] = const [];
        return;
      }
      if (previous != null && _observationListsEqual(previous, items)) {
        return;
      }
      _observationsByPage[page] = List<MemorizationObservation>.unmodifiable(
        items,
      );
      _invalidatePage(page);
    } finally {
      _loadingPages.remove(page);
    }
  }

  static bool _observationListsEqual(
    List<MemorizationObservation> a,
    List<MemorizationObservation> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i];
      final y = b[i];
      if (x.id != y.id ||
          x.type != y.type ||
          x.note != y.note ||
          x.repeatCount != y.repeatCount ||
          x.isMastered != y.isMastered ||
          x.start != y.start ||
          x.end != y.end) {
        return false;
      }
    }
    return true;
  }

  Future<MemorizationObservation> createObservation(
    int page,
    WordPosition a,
    WordPosition b,
    ObservationType type,
    String? note,
  ) async {
    final created = await _repository.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: page,
        a: a,
        b: b,
        type: type,
        note: note,
      ),
    );
    if (_disposed) return created;
    if (created.id != null) {
      await _sessionRepository.logEvent(
        sessionId: _activeSession?.id,
        observationId: created.id!,
        action: SessionEventAction.created,
      );
      if (_activeSession != null) {
        _activeSessionObservationIds = {
          ..._activeSessionObservationIds,
          created.id!,
        };
      }
    }
    if (_disposed) return created;
    final list = List<MemorizationObservation>.from(
      _observationsByPage[page] ?? const [],
    )..add(created);
    _setPageObservations(page, list);
    return created;
  }

  Future<void> updateObservation(
    MemorizationObservation observation,
    ObservationType type,
    String? note,
  ) async {
    final id = observation.id;
    if (id == null) return;
    await _repository.updateObservation(id, type: type, note: note);
    if (_disposed) return;
    _updateCachedObservation(
      observation.pageNumber,
      id,
      (o) => o.copyWith(type: type, note: note, clearNote: note == null),
    );
  }

  Future<void> deleteObservation(MemorizationObservation observation) async {
    final id = observation.id;
    if (id == null) return;
    await _repository.deleteObservation(id);
    if (_disposed) return;
    if (_activeSessionObservationIds.contains(id)) {
      _activeSessionObservationIds = Set<int>.from(_activeSessionObservationIds)
        ..remove(id);
    }
    final list = List<MemorizationObservation>.from(
      _observationsByPage[observation.pageNumber] ?? const [],
    )..removeWhere((o) => o.id == id);
    _setPageObservations(observation.pageNumber, list);
  }

  Future<void> incrementRepeatCount(MemorizationObservation observation) async {
    final id = observation.id;
    if (id == null) return;
    final nextCount = await _repository.incrementRepeatCount(id);
    await _sessionRepository.logEvent(
      sessionId: _activeSession?.id,
      observationId: id,
      action: SessionEventAction.repeated,
    );
    if (_disposed) return;
    if (_activeSession != null) {
      _activeSessionObservationIds = {..._activeSessionObservationIds, id};
    }
    _updateCachedObservation(
      observation.pageNumber,
      id,
      (o) => o.copyWith(repeatCount: nextCount, isMastered: false),
    );
  }

  Future<void> setMastered(
    MemorizationObservation observation,
    bool isMastered,
  ) async {
    final id = observation.id;
    if (id == null) return;
    await _repository.setMastered(id, isMastered);
    if (isMastered) {
      await _sessionRepository.logEvent(
        sessionId: _activeSession?.id,
        observationId: id,
        action: SessionEventAction.mastered,
      );
      if (_activeSession != null) {
        _activeSessionObservationIds = {..._activeSessionObservationIds, id};
      }
    }
    if (_disposed) return;
    _updateCachedObservation(
      observation.pageNumber,
      id,
      (o) => o.copyWith(isMastered: isMastered),
    );
  }

  void _updateCachedObservation(
    int pageNumber,
    int id,
    MemorizationObservation Function(MemorizationObservation) transform,
  ) {
    final list = List<MemorizationObservation>.from(
      _observationsByPage[pageNumber] ?? const [],
    );
    final idx = list.indexWhere((o) => o.id == id);
    if (idx != -1) {
      list[idx] = transform(list[idx]);
      _setPageObservations(pageNumber, list);
    }
  }

  void clearCacheAndReload(int currentPage) {
    _observationsByPage.clear();
    _invalidateAllPages();
    notifyListeners();
    preloadAround(currentPage);
    loadActiveSession();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final notifier in _pageNotifiers.values) {
      notifier.dispose();
    }
    _pageNotifiers.clear();
    super.dispose();
  }
}
