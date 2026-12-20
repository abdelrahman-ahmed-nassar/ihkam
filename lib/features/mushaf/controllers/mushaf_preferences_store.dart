import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/accounts/account_preferences.dart';
import '../../memorization/models/observation_display_mode.dart';
import '../../memorization/models/observation_type.dart';

/// Persisted display and reading preferences for the Mushaf screen.
class MushafPreferencesStore {
  static const lastPageKey = AccountPreferences.lastPageKey;
  static const showMarkersKey = AccountPreferences.showMarkersKey;
  static const displayModeKey = AccountPreferences.displayModeKey;
  static const visibleMarkerTypesKey = AccountPreferences.visibleMarkerTypesKey;
  static const showGharibKey = AccountPreferences.showGharibKey;
  static const showTopicsKey = AccountPreferences.showTopicsKey;

  SharedPreferences? _prefs;

  Future<SharedPreferences> _getPrefs() async =>
      _prefs ??= await SharedPreferences.getInstance();

  /// Loads persisted Mushaf display preferences from [SharedPreferences].
  Future<
      ({
        ObservationDisplayMode? displayMode,
        Set<ObservationType>? visibleMarkerTypes,
        bool? showGharib,
        bool? showTopics,
      })> load() async {
    final prefs = await _getPrefs();

    ObservationDisplayMode? displayMode;
    final savedMode = prefs.getString(
      AccountPreferences.scopedKey(displayModeKey),
    );
    if (savedMode != null) {
      displayMode = ObservationDisplayMode.fromKey(savedMode);
    } else {
      final savedShow = prefs.getBool(
        AccountPreferences.scopedKey(showMarkersKey),
      );
      if (savedShow != null) {
        displayMode = savedShow
            ? ObservationDisplayMode.markers
            : ObservationDisplayMode.off;
      }
    }

    Set<ObservationType>? visibleTypes;
    final savedTypes = prefs.getStringList(
      AccountPreferences.scopedKey(visibleMarkerTypesKey),
    );
    if (savedTypes != null) {
      visibleTypes = ObservationType.values
          .where((t) => savedTypes.contains(t.key))
          .toSet();
    }

    final showGharib = prefs.getBool(
      AccountPreferences.scopedKey(showGharibKey),
    );
    final showTopics = prefs.getBool(
      AccountPreferences.scopedKey(showTopicsKey),
    );
    return (
      displayMode: displayMode,
      visibleMarkerTypes: visibleTypes,
      showGharib: showGharib,
      showTopics: showTopics,
    );
  }

  Future<void> saveDisplayMode(ObservationDisplayMode mode) async {
    final prefs = await _getPrefs();
    await prefs.setString(
      AccountPreferences.scopedKey(displayModeKey),
      mode.key,
    );
    await prefs.setBool(
      AccountPreferences.scopedKey(showMarkersKey),
      mode != ObservationDisplayMode.off,
    );
  }

  Future<void> saveVisibleMarkerTypes(Set<ObservationType> types) async {
    final prefs = await _getPrefs();
    await prefs.setStringList(
      AccountPreferences.scopedKey(visibleMarkerTypesKey),
      types.map((t) => t.key).toList(),
    );
  }

  Future<void> saveShowGharib(bool value) async {
    final prefs = await _getPrefs();
    await prefs.setBool(
      AccountPreferences.scopedKey(showGharibKey),
      value,
    );
  }

  Future<void> saveShowTopics(bool value) async {
    final prefs = await _getPrefs();
    await prefs.setBool(
      AccountPreferences.scopedKey(showTopicsKey),
      value,
    );
  }

  Future<void> saveLastPage(int page) async {
    final prefs = await _getPrefs();
    await prefs.setInt(
      AccountPreferences.scopedKey(lastPageKey),
      page,
    );
  }

  static bool typesEqual(Set<ObservationType> a, Set<ObservationType> b) =>
      setEquals(a, b);
}
