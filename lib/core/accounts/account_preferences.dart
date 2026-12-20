import 'package:shared_preferences/shared_preferences.dart';

import 'user_account.dart';

/// Namespaces per-account [SharedPreferences] keys while keeping the legacy
/// `'default'` account unprefixed for seamless upgrades and test compatibility.
abstract final class AccountPreferences {
  static const String lastPageKey = 'last_read_page';
  static const String showMarkersKey = 'show_markers';
  static const String displayModeKey = 'observation_display_mode';
  static const String visibleMarkerTypesKey = 'visible_marker_types';
  static const String showGharibKey = 'show_gharib_highlights';
  static const String showTopicsKey = 'show_topical_division';
  static const String selectedTafsirSourceKey = 'selected_tafsir_source_id';
  static const String themeStyleKey = 'app_theme_style';
  static const String nightModeKey = 'app_night_mode';

  static const List<String> _legacyDefaultKeys = [
    lastPageKey,
    showMarkersKey,
    displayModeKey,
    visibleMarkerTypesKey,
    showGharibKey,
    showTopicsKey,
    selectedTafsirSourceKey,
    themeStyleKey,
    nightModeKey,
  ];

  static String activeAccountId = UserAccount.defaultId;

  static String scopedKey(String baseKey, [String? accountId]) {
    final id = accountId ?? activeAccountId;
    if (id == UserAccount.defaultId) return baseKey;
    return 'profile_${id}_$baseKey';
  }

  static String prefixFor(String accountId) => 'profile_${accountId}_';

  /// Removes all persisted per-account preferences for [accountId].
  static Future<void> clearForAccount(
    SharedPreferences prefs,
    String accountId,
  ) async {
    if (accountId == UserAccount.defaultId) {
      for (final key in _legacyDefaultKeys) {
        await prefs.remove(key);
      }
      return;
    }
    final prefix = prefixFor(accountId);
    final toRemove = prefs
        .getKeys()
        .where((k) => k.startsWith(prefix))
        .toList(growable: false);
    for (final key in toRemove) {
      await prefs.remove(key);
    }
  }
}
