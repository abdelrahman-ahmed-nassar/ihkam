import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_colors.dart';
import 'app_update_checker.dart';

/// Modal bottom sheet prompting the user to update the app.
///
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
    final palette =
        Theme.of(context).extension<AppPalette>() ?? AppPalette.parchment;
    final bottomPadding = MediaQuery.viewPaddingOf(context).bottom;
    const bannerBg = Color(0xFF13462E);
    const bannerGold = Color(0xFFD4B26A);

    return PopScope(
      canPop: !isForced,
      child: Container(
        decoration: BoxDecoration(
          color: palette.paperBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Container(
                width: double.infinity,
                height: 168,
                color: bannerBg,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Positioned.fill(
                      child: CustomPaint(
                        painter: _GeometricBannerPainter(
                          lineColor: Color(0x22D4B26A),
                        ),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset(
                          'assets/icon/app_icon_foreground.png',
                          width: 68,
                          height: 68,
                          color: bannerGold,
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x33D4B26A),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: const Color(0x55D4B26A),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.auto_awesome_rounded,
                                size: 14,
                                color: bannerGold,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'تحديث جديد',
                                style: TextStyle(
                                  color: bannerGold,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'إصدار جديد من إحكام',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.ink,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isForced
                  ? 'هذا الإصدار لم يعد مدعومًا، يرجى تحديث التطبيق للمتابعة.'
                  : 'يتوفر إصدار جديد من تطبيق إحكام بتحسينات ومزايا جديدة.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.mutedInk,
                fontSize: 14,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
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
                    size: 20,
                    color: palette.mutedInk,
                  ),
                ),
                Expanded(
                  child: _VersionBox(
                    label: 'الإصدار الجديد',
                    version: info.version.isNotEmpty
                        ? info.version
                        : '${info.build}',
                    bgColor: palette.accentGreen.withValues(alpha: 0.14),
                    borderColor: palette.accentGreen.withValues(alpha: 0.35),
                    labelColor: palette.accentGreen,
                    versionColor: palette.accentGreen,
                  ),
                ),
              ],
            ),
            if (info.notes.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxHeight: 110),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.cardBg,
                  borderRadius: BorderRadius.circular(14),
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
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: bannerBg,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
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
                icon: const Icon(
                  Icons.download_rounded,
                  size: 20,
                  color: bannerGold,
                ),
                label: const Text(
                  'حدّث الآن',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            if (!isForced) ...[
              const SizedBox(height: 8),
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _GeometricBannerPainter extends CustomPainter {
  final Color lineColor;

  const _GeometricBannerPainter({required this.lineColor});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(center, size.height * 0.62, paint);
    canvas.drawCircle(center, size.height * 0.88, paint);

    final rectSize = size.height * 0.95;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(0.785398); // 45 degrees
    canvas.drawRect(
      Rect.fromCenter(center: Offset.zero, width: rectSize, height: rectSize),
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GeometricBannerPainter oldDelegate) {
    return oldDelegate.lineColor != lineColor;
  }
}
