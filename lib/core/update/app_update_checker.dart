import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class AppUpdateInfo {
  final String version;
  final int build;
  final String updateUrl;
  final String notes;

  const AppUpdateInfo({
    required this.version,
    required this.build,
    required this.updateUrl,
    required this.notes,
  });

  factory AppUpdateInfo.fromJson(Map<String, dynamic> json) {
    return AppUpdateInfo(
      version: (json['version'] as String? ?? '').trim(),
      build: (json['build'] as num?)?.toInt() ?? 0,
      updateUrl: (json['update_url'] as String? ?? '').trim(),
      notes: (json['notes'] as String? ?? '').trim(),
    );
  }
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
  static const Duration _checkInterval = Duration(hours: 24);

  /// Checks for a newer app release in the background without blocking startup.
  ///
  /// Fails silently when offline or when `ENABLE_UPDATE_CHECK=false`.
  static Future<void> checkInBackground(BuildContext context) async {
    if (!_enabled) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final lastCheckMs = prefs.getInt(_lastCheckKey) ?? 0;
      if (nowMs - lastCheckMs < _checkInterval.inMilliseconds) {
        return;
      }

      final packageInfo = await PackageInfo.fromPlatform();
      final currentBuild = int.tryParse(packageInfo.buildNumber) ?? 0;
      if (currentBuild <= 0) return;

      final remote = await _fetchVersionInfo();
      await prefs.setInt(_lastCheckKey, nowMs);

      if (remote == null || remote.build <= currentBuild) return;
      if (remote.updateUrl.isEmpty) return;

      final dismissedBuild = prefs.getInt(_dismissedBuildKey) ?? 0;
      if (dismissedBuild >= remote.build) return;

      if (!context.mounted) return;
      await _showUpdateDialog(context, prefs, remote);
    } catch (_) {
      // Offline-first app: ignore network, timeout, or platform errors silently.
    }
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

  static Future<void> _showUpdateDialog(
    BuildContext context,
    SharedPreferences prefs,
    AppUpdateInfo info,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('تحديث جديد متوفر'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                info.version.isNotEmpty
                    ? 'يتوفر إصدار جديد من إحكام (${info.version}).'
                    : 'يتوفر إصدار جديد من تطبيق إحكام.',
              ),
              if (info.notes.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  info.notes,
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await prefs.setInt(_dismissedBuildKey, info.build);
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
              },
              child: const Text('تجاهل هذا الإصدار'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('لاحقاً'),
            ),
            FilledButton(
              onPressed: () async {
                final uri = Uri.tryParse(info.updateUrl);
                if (uri != null) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
              },
              child: const Text('تحديث'),
            ),
          ],
        );
      },
    );
  }
}
