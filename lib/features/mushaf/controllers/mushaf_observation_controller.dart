import 'package:flutter/foundation.dart';
import 'package:qcf_quran/qcf_quran.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../memorization/data/observation_repository.dart';
import '../../memorization/models/memorization_observation.dart';
import '../../memorization/models/observation_display_mode.dart';
import '../../memorization/models/observation_type.dart';

/// Manages Mushaf page observation caching, preloading, CRUD operations,
/// and marker visibility / last-page preferences.
class MushafObservationController extends ChangeNotifier {
  static const lastPageKey = 'last_read_page';
  static const showMarkersKey = 'show_markers';
  static const displayModeKey = 'observation_display_mode';
  static const visibleMarkerTypesKey = 'visible_marker_types';

  final ObservationRepository _repository;
  final Map<int, List<MemorizationObservation>> _observationsByPage = {};
  final Set<int> _loadingPages = {};

  SharedPreferences? _prefs;
  ObservationDisplayMode _displayMode = ObservationDisplayMode.markers;
  Set<ObservationType> _visibleMarkerTypes =
      Set<ObservationType>.from(ObservationType.values);
  bool _disposed = false;

  MushafObservationController({ObservationRepository? repository})
      : _repository = repository ?? ObservationRepository.instance;

  ObservationDisplayMode get displayMode => _displayMode;

  bool get showMarkers => _displayMode != ObservationDisplayMode.off;

  Set<ObservationType> get visibleMarkerTypes =>
      Set.unmodifiable(_visibleMarkerTypes);

  List<MemorizationObservation> observationsForPage(int page) {
    if (_displayMode == ObservationDisplayMode.off ||
        _visibleMarkerTypes.isEmpty) {
      return const [];
    }
    final all = _observationsByPage[page];
    if (all == null || all.isEmpty) return const [];
    return all
        .where(
          (o) => !o.isMastered && _visibleMarkerTypes.contains(o.type),
        )
        .toList(growable: false);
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

    if (changed) notifyListeners();
  }

  Future<void> setDisplayMode(ObservationDisplayMode mode) async {
    if (mode == _displayMode) return;
    _displayMode = mode;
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
    notifyListeners();
    final prefs = await _getPrefs();
    await prefs.setStringList(
      visibleMarkerTypesKey,
      updated.map((t) => t.key).toList(),
    );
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
      _observationsByPage[page] = items;
      notifyListeners();
    } finally {
      _loadingPages.remove(page);
    }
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
    final list = List<MemorizationObservation>.from(
      _observationsByPage[page] ?? const [],
    )..add(created);
    _observationsByPage[page] = list;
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
      _observationsByPage[observation.pageNumber] = list;
      notifyListeners();
    }
  }

  Future<void> deleteObservation(MemorizationObservation observation) async {
    final id = observation.id;
    if (id == null) return;
    await _repository.deleteObservation(id);
    if (_disposed) return;
    final list = List<MemorizationObservation>.from(
      _observationsByPage[observation.pageNumber] ?? const [],
    )..removeWhere((o) => o.id == id);
    _observationsByPage[observation.pageNumber] = list;
    notifyListeners();
  }

  Future<void> incrementRepeatCount(MemorizationObservation observation) async {
    final id = observation.id;
    if (id == null) return;
    final nextCount = await _repository.incrementRepeatCount(id);
    if (_disposed) return;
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
      _observationsByPage[pageNumber] = list;
      notifyListeners();
    }
  }

  void clearCacheAndReload(int currentPage) {
    _observationsByPage.clear();
    notifyListeners();
    preloadAround(currentPage);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
