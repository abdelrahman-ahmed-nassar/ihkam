import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Thin wrapper around [WakelockPlus] that deduplicates redundant calls and
/// safely ignores missing platform implementations.
class ReadingWakelock {
  ReadingWakelock._();

  static bool? _lastEnabled;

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
