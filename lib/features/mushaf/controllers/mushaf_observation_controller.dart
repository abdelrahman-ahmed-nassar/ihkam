import 'package:flutter/foundation.dart';
import 'package:qcf_quran/qcf_quran.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../memorization/data/observation_repository.dart';
import '../../memorization/models/memorization_observation.dart';

/// Manages Mushaf page observation caching, preloading, CRUD operations,
/// and marker visibility / last-page preferences.
class MushafObservationController extends ChangeNotifier {
  static const lastPageKey = 'last_read_page';
  static const showMarkersKey = 'show_markers';

  final ObservationRepository _repository;
  final Map<int, List<MemorizationObservation>> _observationsByPage = {};
  final Set<int> _loadingPages = {};

  SharedPreferences? _prefs;
  bool _showMarkers = true;
  bool _disposed = false;

  MushafObservationController({ObservationRepository? repository})
      : _repository = repository ?? ObservationRepository.instance;

  bool get showMarkers => _showMarkers;

  List<MemorizationObservation> observationsForPage(int page) {
    if (!_showMarkers) return const [];
    return _observationsByPage[page] ?? const [];
  }

  Future<SharedPreferences> _getPrefs() async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<void> loadPreferences() async {
    final prefs = await _getPrefs();
    final saved = prefs.getBool(showMarkersKey);
    if (saved != null && saved != _showMarkers && !_disposed) {
      _showMarkers = saved;
      notifyListeners();
    }
  }

  Future<void> setShowMarkers(bool value) async {
    if (value == _showMarkers) return;
    _showMarkers = value;
    notifyListeners();
    final prefs = await _getPrefs();
    await prefs.setBool(showMarkersKey, value);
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
