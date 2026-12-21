import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_colors.dart';
import '../widgets/sheet_handle.dart';
import 'app_update_checker.dart';

/// Modal bottom sheet prompting the user to update the app.
///
/// Uses the active [AppPalette] tokens and standard 20px sheet radius.
/// When [isForced] is true, the sheet cannot be dismissed and blocks the app
/// until the user installs a supported version.
class UpdatePromptSheet extends StatelessWidget {
  final AppUpdateInfo info;
  final String currentVersion;
  final bool isForced;
  final VoidCallback? onDismiss;
  final VoidCallback? onIgnore;

  const UpdatePromptSheet({
    super.key,
    required this.info,
    required this.currentVersion,
    required this.isForced,
    this.onDismiss,
    this.onIgnore,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final bottomPadding = MediaQuery.viewPaddingOf(context).bottom;

    return PopScope(
      canPop: !isForced,
      child: Container(
        decoration: BoxDecoration(
          color: palette.paperBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!isForced) ...[
              const SheetHandle(),
              const SizedBox(height: 16),
            ] else
              const SizedBox(height: 12),
            Center(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: palette.borderSubtle),
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.asset(
                  'assets/icon/app_icon.png',
                  width: 64,
                  height: 64,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: palette.accentGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: palette.accentGreen.withValues(alpha: 0.28),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.system_update_rounded,
                      size: 14,
                      color: palette.accentGreen,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isForced ? 'تحديث إلزامي' : 'تحديث جديد',
                      style: TextStyle(
                        color: palette.accentGreen,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'إصدار جديد من إحكام',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.ink,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isForced
                  ? 'هذا الإصدار لم يعد مدعومًا، يرجى تحديث التطبيق للمتابعة.'
                  : 'يتوفر إصدار جديد من تطبيق إحكام بتحسينات ومزايا جديدة.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.mutedInk,
                fontSize: 13.5,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: _VersionBox(
                    label: 'الإصدار الحالي',
                    version: currentVersion,
                    bgColor: palette.cardBg,
                    borderColor: palette.borderSubtle,
                    labelColor: palette.mutedInk,
                    versionColor: palette.ink,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Icon(
                    Icons.arrow_back_rounded,
                    size: 18,
                    color: palette.mutedInk,
                  ),
                ),
                Expanded(
                  child: _VersionBox(
                    label: 'الإصدار الجديد',
                    version: info.version.isNotEmpty
                        ? info.version
                        : '${info.build}',
                    bgColor: palette.accentGreen.withValues(alpha: 0.12),
                    borderColor: palette.accentGreen.withValues(alpha: 0.32),
                    labelColor: palette.accentGreen,
                    versionColor: palette.accentGreen,
                  ),
                ),
              ],
            ),
            if (info.notes.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                constraints: const BoxConstraints(maxHeight: 110),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.borderSubtle),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    info.notes,
                    style: TextStyle(
                      color: palette.ink,
                      fontSize: 12.5,
                      height: 1.55,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              height: 48,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accentGreen,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () async {
                  final uri = Uri.tryParse(info.updateUrl);
                  if (uri != null) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                  if (!isForced && context.mounted) {
                    onDismiss?.call();
                  }
                },
                icon: const Icon(Icons.download_rounded, size: 19),
                label: const Text(
                  'حدّث الآن',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            if (!isForced) ...[
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                    onPressed: onIgnore,
                    child: Text(
                      'تجاهل هذا الإصدار',
                      style: TextStyle(color: palette.mutedInk),
                    ),
                  ),
                  const SizedBox(width: 12),
                  TextButton(
                    onPressed: onDismiss,
                    child: Text(
                      'لاحقاً',
                      style: TextStyle(color: palette.ink),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _VersionBox extends StatelessWidget {
  final String label;
  final String version;
  final Color bgColor;
  final Color borderColor;
  final Color labelColor;
  final Color versionColor;

  const _VersionBox({
    required this.label,
    required this.version,
    required this.bgColor,
    required this.borderColor,
    required this.labelColor,
    required this.versionColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              color: labelColor,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            version,
            style: TextStyle(
              color: versionColor,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
