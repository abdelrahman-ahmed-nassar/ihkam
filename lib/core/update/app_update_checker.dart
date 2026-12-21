import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'update_prompt_sheet.dart';

class AppUpdateInfo {
  final String version;
  final int build;
  final int minBuild;
  final String updateUrl;
  final String notes;

  const AppUpdateInfo({
    required this.version,
    required this.build,
    required this.minBuild,
    required this.updateUrl,
    required this.notes,
  });

  factory AppUpdateInfo.fromJson(Map<String, dynamic> json) {
    return AppUpdateInfo(
      version: (json['version'] as String? ?? '').trim(),
      build: (json['build'] as num?)?.toInt() ?? 0,
      minBuild: (json['min_build'] as num?)?.toInt() ?? 0,
      updateUrl: (json['update_url'] as String? ?? '').trim(),
      notes: (json['notes'] as String? ?? '').trim(),
    );
  }

  Map<String, dynamic> toJson() => {
    'version': version,
    'build': build,
    'min_build': minBuild,
    'update_url': updateUrl,
    'notes': notes,
  };
}

class AppUpdateChecker {
  static const bool _enabled = bool.fromEnvironment(
    'ENABLE_UPDATE_CHECK',
    defaultValue: true,
  );

  static const String _versionUrl = String.fromEnvironment(
    'UPDATE_VERSION_URL',
    defaultValue:
        'https://abdelrahman-ahmed-nassar.github.io/ihkam-mobile/version.json',
  );

  static const String _lastCheckKey = 'update_last_check_ms';
  static const String _dismissedBuildKey = 'update_dismissed_build';
  static const String _cachedForcedInfoKey = 'update_cached_forced_info';
  static const Duration _checkInterval = Duration(hours: 24);

  static bool _checkedThisSession = false;

  /// Checks for a newer app release in the background without blocking startup.
  ///
  /// Fails silently when offline or when `ENABLE_UPDATE_CHECK=false`.
  /// If a cached or remote `min_build` exceeds the current build, shows a
  /// non-dismissible force-update sheet.
  static Future<void> checkInBackground(BuildContext context) async {
    if (!_enabled) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final packageInfo = await PackageInfo.fromPlatform();
      final currentBuild = int.tryParse(packageInfo.buildNumber) ?? 0;
      if (currentBuild <= 0) return;

      // If we already know this build is unsupported from a previous check,
      // enforce the block immediately even while offline.
      final cachedForced = _readCachedForcedInfo(prefs);
      if (cachedForced != null &&
          cachedForced.minBuild > currentBuild &&
          cachedForced.updateUrl.isNotEmpty) {
        if (!context.mounted) return;
        await _showUpdateSheet(
          context,
          prefs,
          cachedForced,
          currentVersion: packageInfo.version,
          isForced: true,
        );
        return;
      }

      if (_checkedThisSession) return;
      _checkedThisSession = true;

      final remote = await _fetchVersionInfo();
      if (remote == null) return;

      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final lastCheckMs = prefs.getInt(_lastCheckKey) ?? 0;
      await prefs.setInt(_lastCheckKey, nowMs);

      final isForced = remote.minBuild > currentBuild;
      if (isForced) {
        await prefs.setString(
          _cachedForcedInfoKey,
          jsonEncode(remote.toJson()),
        );
      } else {
        await prefs.remove(_cachedForcedInfoKey);
      }

      if (remote.updateUrl.isEmpty) return;

      if (isForced) {
        if (!context.mounted) return;
        await _showUpdateSheet(
          context,
          prefs,
          remote,
          currentVersion: packageInfo.version,
          isForced: true,
        );
        return;
      }

      if (remote.build <= currentBuild) return;
      if (nowMs - lastCheckMs < _checkInterval.inMilliseconds) return;

      final dismissedBuild = prefs.getInt(_dismissedBuildKey) ?? 0;
      if (dismissedBuild >= remote.build) return;

      if (!context.mounted) return;
      await _showUpdateSheet(
        context,
        prefs,
        remote,
        currentVersion: packageInfo.version,
        isForced: false,
      );
    } catch (_) {
      // Offline-first app: ignore network, timeout, or platform errors silently.
    }
  }

  static AppUpdateInfo? _readCachedForcedInfo(SharedPreferences prefs) {
    final raw = prefs.getString(_cachedForcedInfoKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AppUpdateInfo.fromJson(decoded);
      }
    } catch (_) {}
    return null;
  }

  static Future<AppUpdateInfo?> _fetchVersionInfo() async {
    final uri = Uri.tryParse(_versionUrl);
    if (uri == null || !uri.hasScheme) return null;

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final request = await client
          .getUrl(uri)
          .timeout(const Duration(seconds: 4));
      final response = await request.close().timeout(
        const Duration(seconds: 4),
      );
      if (response.statusCode != HttpStatus.ok) return null;

      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 4));
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return null;

      return AppUpdateInfo.fromJson(decoded);
    } finally {
      client.close(force: true);
    }
  }

  static Future<void> _showUpdateSheet(
    BuildContext context,
    SharedPreferences prefs,
    AppUpdateInfo info, {
    required String currentVersion,
    required bool isForced,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isDismissible: !isForced,
      enableDrag: !isForced,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return UpdatePromptSheet(
          info: info,
          currentVersion: currentVersion,
          isForced: isForced,
          onDismiss: () {
            if (sheetContext.mounted) {
              Navigator.of(sheetContext).pop();
            }
          },
          onIgnore: () async {
            await prefs.setInt(_dismissedBuildKey, info.build);
            if (sheetContext.mounted) {
              Navigator.of(sheetContext).pop();
            }
          },
        );
      },
    );
  }
}
