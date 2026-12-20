import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/mushaf/models/word_selection_mode.dart';
import '../accounts/account_preferences.dart';
import 'app_colors.dart';

/// Manages the active [AppThemeStyle], Night Mode, and reading preferences
/// ([keepScreenOn], [wordSelectionMode]), persisted in [SharedPreferences].
class AppThemeController extends ChangeNotifier {
  static const themeStyleKey = AccountPreferences.themeStyleKey;
  static const nightModeKey = AccountPreferences.nightModeKey;
  static const keepScreenOnKey = 'app_keep_screen_on';
  static const wordSelectionModeKey = 'app_word_selection_mode';

  AppThemeStyle _style;
  bool _isNightMode;
  bool _keepScreenOn;
  WordSelectionMode _wordSelectionMode;

  AppThemeController({
    AppThemeStyle initialStyle = AppThemeStyle.parchment,
    bool initialNightMode = false,
    bool initialKeepScreenOn = true,
    WordSelectionMode initialWordSelectionMode = WordSelectionMode.tapHandles,
  })  : _style = initialStyle,
        _isNightMode = initialNightMode,
        _keepScreenOn = initialKeepScreenOn,
        _wordSelectionMode = initialWordSelectionMode;

  AppThemeStyle get style => _style;
  bool get isNightMode => _isNightMode;
  bool get keepScreenOn => _keepScreenOn;
  WordSelectionMode get wordSelectionMode => _wordSelectionMode;

  AppPalette get palette => AppPalette.resolve(
        style: _style,
        isNightMode: _isNightMode,
      );

  /// Loads persisted theme settings from [prefs] (or [SharedPreferences.getInstance]).
  static Future<AppThemeController> load([SharedPreferences? prefs]) async {
    final p = prefs ?? await SharedPreferences.getInstance();
    final style = AppThemeStyle.fromKey(
      p.getString(AccountPreferences.scopedKey(themeStyleKey)),
    );
    final isNightMode =
        p.getBool(AccountPreferences.scopedKey(nightModeKey)) ?? false;
    final keepScreenOn = p.getBool(keepScreenOnKey) ?? true;
    final wordSelectionMode = WordSelectionMode.fromKey(
      p.getString(wordSelectionModeKey),
    );
    return AppThemeController(
      initialStyle: style,
      initialNightMode: isNightMode,
      initialKeepScreenOn: keepScreenOn,
      initialWordSelectionMode: wordSelectionMode,
    );
  }

  /// Reloads theme settings for the currently active account.
  Future<void> reload([SharedPreferences? prefs]) async {
    final p = prefs ?? await SharedPreferences.getInstance();
    final nextStyle = AppThemeStyle.fromKey(
      p.getString(AccountPreferences.scopedKey(themeStyleKey)),
    );
    final nextNightMode =
        p.getBool(AccountPreferences.scopedKey(nightModeKey)) ?? false;
    if (_style == nextStyle && _isNightMode == nextNightMode) return;
    _style = nextStyle;
    _isNightMode = nextNightMode;
    notifyListeners();
  }

  Future<void> setStyle(AppThemeStyle style) async {
    if (_style == style && !_isNightMode) return;
    _style = style;
    _isNightMode = false;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setString(AccountPreferences.scopedKey(themeStyleKey), style.key),
      prefs.setBool(AccountPreferences.scopedKey(nightModeKey), false),
    ]);
  }

  Future<void> setNightMode(bool enabled) async {
    if (_isNightMode == enabled) return;
    _isNightMode = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AccountPreferences.scopedKey(nightModeKey), enabled);
  }

  Future<void> setKeepScreenOn(bool enabled) async {
    if (_keepScreenOn == enabled) return;
    _keepScreenOn = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(keepScreenOnKey, enabled);
  }

  Future<void> setWordSelectionMode(WordSelectionMode mode) async {
    if (_wordSelectionMode == mode) return;
    _wordSelectionMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(wordSelectionModeKey, mode.key);
  }

  static AppThemeController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AppThemeScope>()
        ?.notifier;
  }
}

/// Inherited scope exposing [AppThemeController] to descendant widgets.
class AppThemeScope extends InheritedNotifier<AppThemeController> {
  const AppThemeScope({
    super.key,
    required AppThemeController controller,
    required super.child,
  }) : super(notifier: controller);
}
