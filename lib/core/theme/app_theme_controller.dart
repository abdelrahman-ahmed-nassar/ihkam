import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_colors.dart';

/// Manages the active [AppThemeStyle] and Night Mode state, persisted in
/// [SharedPreferences].
class AppThemeController extends ChangeNotifier {
  static const themeStyleKey = 'app_theme_style';
  static const nightModeKey = 'app_night_mode';

  AppThemeStyle _style;
  bool _isNightMode;

  AppThemeController({
    AppThemeStyle initialStyle = AppThemeStyle.parchment,
    bool initialNightMode = false,
  })  : _style = initialStyle,
        _isNightMode = initialNightMode;

  AppThemeStyle get style => _style;
  bool get isNightMode => _isNightMode;

  AppPalette get palette => AppPalette.resolve(
        style: _style,
        isNightMode: _isNightMode,
      );

  /// Loads persisted theme settings from [prefs] (or [SharedPreferences.getInstance]).
  static Future<AppThemeController> load([SharedPreferences? prefs]) async {
    final p = prefs ?? await SharedPreferences.getInstance();
    final style = AppThemeStyle.fromKey(p.getString(themeStyleKey));
    final isNightMode = p.getBool(nightModeKey) ?? false;
    return AppThemeController(
      initialStyle: style,
      initialNightMode: isNightMode,
    );
  }

  Future<void> setStyle(AppThemeStyle style) async {
    if (_style == style && !_isNightMode) return;
    _style = style;
    _isNightMode = false;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setString(themeStyleKey, style.key),
      prefs.setBool(nightModeKey, false),
    ]);
  }

  Future<void> setNightMode(bool enabled) async {
    if (_isNightMode == enabled) return;
    _isNightMode = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(nightModeKey, enabled);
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
