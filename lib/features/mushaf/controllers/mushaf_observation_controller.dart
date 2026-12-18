import 'package:flutter/foundation.dart';
import 'package:qcf_quran/qcf_quran.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/quran/quran_metadata.dart';
import '../../memorization/data/observation_repository.dart';
import '../../memorization/data/session_repository.dart';
import '../../memorization/models/memorization_observation.dart';
import '../../memorization/models/observation_display_mode.dart';
import '../../memorization/models/review_session.dart';

/// Manages Mushaf page observation caching, preloading, CRUD operations,
/// active review sessions, and marker visibility / last-page preferences.
class MushafObservationController extends ChangeNotifier {
  static const lastPageKey = 'last_read_page';
  static const showMarkersKey = 'show_markers';
  static const displayModeKey = 'observation_display_mode';
  static const visibleMarkerTypesKey = 'visible_marker_types';
  static const showGharibKey = 'show_gharib_highlights';

  final ObservationRepository _repository;
  final SessionRepository _sessionRepository;
  final Map<int, List<MemorizationObservation>> _observationsByPage = {};
  final Map<int, List<MemorizationObservation>> _filteredByPage = {};
  final Map<int, ValueNotifier<int>> _pageNotifiers = {};
  final Set<int> _loadingPages = {};

  SharedPreferences? _prefs;
  ObservationDisplayMode _displayMode = ObservationDisplayMode.markers;
  Set<ObservationType> _visibleMarkerTypes =
      Set<ObservationType>.from(ObservationType.values);
  bool _showGharib = false;
  ReviewSession? _activeSession;
  Set<int> _activeSessionObservationIds = {};
  bool _filterToActiveSession = true;
  Set<int> _revealedGlobalAyahs = {};
  bool _disposed = false;

  MushafObservationController({
    ObservationRepository? repository,
    SessionRepository? sessionRepository,
  })  : _repository = repository ?? ObservationRepository.instance,
        _sessionRepository = sessionRepository ?? SessionRepository.instance;

  ObservationDisplayMode get displayMode => _displayMode;

  bool get showMarkers => _displayMode != ObservationDisplayMode.off;

  Set<ObservationType> get visibleMarkerTypes =>
      Set.unmodifiable(_visibleMarkerTypes);

  bool get showGharib => _showGharib;

  ReviewSession? get activeSession => _activeSession;

  int get activeSessionObservationCount => _activeSessionObservationIds.length;

  bool get filterToActiveSession => _filterToActiveSession;

  bool get isSelfTestActive => _activeSession?.mode == SessionMode.selfTest;

  Set<int> get revealedGlobalAyahs => Set.unmodifiable(_revealedGlobalAyahs);

  bool isAyahRevealed(int surah, int verse) {
    if (!isSelfTestActive) return true;
    return _revealedGlobalAyahs.contains(globalAyahId(surah, verse));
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

  Future<SharedPreferences> _getPrefs() async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<void> loadPreferences() async {
    final prefs = await _getPrefs();
    if (_disposed) return;
    var changed = false;

    final savedMode = prefs.getString(displayModeKey);
    if (savedMode != null) {
      final parsedMode = ObservationDisplayMode.fromKey(savedMode);
      if (parsedMode != _displayMode) {
        _displayMode = parsedMode;
        changed = true;
      }
    } else {
      final savedShow = prefs.getBool(showMarkersKey);
      if (savedShow != null) {
        final mapped = savedShow
            ? ObservationDisplayMode.markers
            : ObservationDisplayMode.off;
        if (mapped != _displayMode) {
          _displayMode = mapped;
          changed = true;
        }
      }
    }

    final savedTypes = prefs.getStringList(visibleMarkerTypesKey);
    if (savedTypes != null) {
      final parsed = ObservationType.values
          .where((t) => savedTypes.contains(t.key))
          .toSet();
      if (!setEquals(parsed, _visibleMarkerTypes)) {
        _visibleMarkerTypes = parsed;
        changed = true;
      }
    }

    final savedShowGharib = prefs.getBool(showGharibKey);
    if (savedShowGharib != null && savedShowGharib != _showGharib) {
      _showGharib = savedShowGharib;
      changed = true;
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
      _revealedGlobalAyahs = {};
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
    final ranges = getPageData(pageNumber);
    for (final r in ranges) {
      final surah = int.parse(r['surah'].toString());
      final start = int.parse(r['start'].toString());
      final end = int.parse(r['end'].toString());
      for (var v = start; v <= end; v++) {
        final id = globalAyahId(surah, v);
        if (!_revealedGlobalAyahs.contains(id)) {
          _revealedGlobalAyahs = {..._revealedGlobalAyahs, id};
          _bumpPage(pageNumber);
          return true;
        }
      }
    }
    return false;
  }

  void hidePageAyahs(int pageNumber) {
    final ranges = getPageData(pageNumber);
    final updated = Set<int>.from(_revealedGlobalAyahs);
    var changed = false;
    for (final r in ranges) {
      final surah = int.parse(r['surah'].toString());
      final start = int.parse(r['start'].toString());
      final end = int.parse(r['end'].toString());
      for (var v = start; v <= end; v++) {
        if (updated.remove(globalAyahId(surah, v))) {
          changed = true;
        }
      }
    }
    if (changed) {
      _revealedGlobalAyahs = updated;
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
      _revealedGlobalAyahs = {};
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
    final prefs = await _getPrefs();
    await prefs.setString(displayModeKey, mode.key);
    await prefs.setBool(showMarkersKey, mode != ObservationDisplayMode.off);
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
    final prefs = await _getPrefs();
    await prefs.setStringList(
      visibleMarkerTypesKey,
      updated.map((t) => t.key).toList(),
    );
  }

  Future<void> toggleGharib() async {
    _showGharib = !_showGharib;
    _invalidateAllPages();
    notifyListeners();
    final prefs = await _getPrefs();
    await prefs.setBool(showGharibKey, _showGharib);
  }

  Future<void> saveLastPage(int page) async {
    final prefs = await _getPrefs();
    await prefs.setInt(lastPageKey, page);
  }

  void preloadAround(int page) {
    loadPage(page);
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

  Future<void> createObservation(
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
    if (_disposed) return;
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
    if (_disposed) return;
    final list = List<MemorizationObservation>.from(
      _observationsByPage[page] ?? const [],
    )..add(created);
    _observationsByPage[page] = List<MemorizationObservation>.unmodifiable(list);
    _invalidatePage(page);
    notifyListeners();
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
    final list = List<MemorizationObservation>.from(
      _observationsByPage[observation.pageNumber] ?? const [],
    );
    final idx = list.indexWhere((o) => o.id == id);
    if (idx != -1) {
      list[idx] = list[idx].copyWith(
        type: type,
        note: note,
        clearNote: note == null,
      );
      _observationsByPage[observation.pageNumber] =
          List<MemorizationObservation>.unmodifiable(list);
      _invalidatePage(observation.pageNumber);
      notifyListeners();
    }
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
    _observationsByPage[observation.pageNumber] =
        List<MemorizationObservation>.unmodifiable(list);
    _invalidatePage(observation.pageNumber);
    notifyListeners();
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
      _observationsByPage[pageNumber] =
          List<MemorizationObservation>.unmodifiable(list);
      _invalidatePage(pageNumber);
      notifyListeners();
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
