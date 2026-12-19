import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Thin wrapper around [WakelockPlus] that tracks active wakelock holders,
/// deduplicates redundant platform calls, and safely ignores missing plugins.
class ReadingWakelock {
  ReadingWakelock._();

  static bool? _lastEnabled;
  static final Set<Object> _activeHolders = <Object>{};

  /// Registers or unregisters [holder] as requiring screen wakelock and
  /// updates [WakelockPlus] only when the aggregate active state changes.
  static Future<void> setEnabledFor(
    Object holder,
    bool enable, {
    bool force = false,
  }) {
    if (enable) {
      _activeHolders.add(holder);
    } else {
      _activeHolders.remove(holder);
    }
    return setEnabled(_activeHolders.isNotEmpty, force: force);
  }

  /// Updates the screen wakelock state when [enable] differs from the last
  /// applied state (or when [force] is true).
  static Future<void> setEnabled(bool enable, {bool force = false}) async {
    if (!force && _lastEnabled == enable) return;
    _lastEnabled = enable;

    try {
      await WakelockPlus.toggle(enable: enable);
    } on MissingPluginException {
      // Ignore when no native wakelock implementation is registered.
    } catch (e) {
      debugPrint('ReadingWakelock toggle($enable) failed: $e');
    }
  }
}
