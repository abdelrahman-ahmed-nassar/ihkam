import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Thin wrapper around [WakelockPlus] that deduplicates redundant calls and
/// safely ignores missing platform implementations (e.g., in headless tests).
class ReadingWakelock {
  ReadingWakelock._();

  static bool? _lastEnabled;

  @visibleForTesting
  static Future<void> Function(bool enable)? debugToggleOverride;

  /// Updates the screen wakelock state when [enable] differs from the last
  /// applied state (or when [force] is true).
  static Future<void> setEnabled(bool enable, {bool force = false}) async {
    if (!force && _lastEnabled == enable) return;
    _lastEnabled = enable;

    final override = debugToggleOverride;
    if (override != null) {
      await override(enable);
      return;
    }

    try {
      await WakelockPlus.toggle(enable: enable);
    } on MissingPluginException {
      // No native wakelock implementation in widget/unit test environments.
    } catch (e) {
      debugPrint('ReadingWakelock toggle($enable) failed: $e');
    }
  }

  @visibleForTesting
  static void resetForTest() {
    _lastEnabled = null;
    debugToggleOverride = null;
  }
}
