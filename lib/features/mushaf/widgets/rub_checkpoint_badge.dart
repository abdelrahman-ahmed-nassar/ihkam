import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/theme/app_colors.dart';

/// Ornamental Mushaf margin badge shown in the swipe gutter beside the line
/// where a Juz, Hizb, or Rub-el-Hizb begins.
class RubCheckpointBadge extends StatelessWidget {
  static const double badgeWidth = 42;
  static const double badgeHeight = 72;

  final int rubId;

  const RubCheckpointBadge({super.key, required this.rubId});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final hizb = ((rubId - 1) ~/ 4) + 1;
    final rubInHizb = (rubId - 1) % 4;
    final isJuzStart = (rubId - 1) % 8 == 0;
    final juz = ((rubId - 1) ~/ 8) + 1;

    final hizbAr = convertToArabicNumber('$hizb');
    final juzAr = convertToArabicNumber('$juz');

    final List<String> lines;
    if (isJuzStart) {
      lines = ['الجزء $juzAr', 'الحزب $hizbAr'];
    } else if (rubInHizb == 0) {
      lines = ['الحزب', hizbAr];
    } else if (rubInHizb == 1) {
      lines = ['ربع', 'الحزب', hizbAr];
    } else if (rubInHizb == 2) {
      lines = ['نصف', 'الحزب', hizbAr];
    } else {
      lines = ['ثلاثة', 'أرباع', 'الحزب', hizbAr];
    }

    return SizedBox(
      width: badgeWidth,
      height: badgeHeight,
      child: CustomPaint(
        painter: _RubBadgePainter(
          accent: palette.accentGreen,
          fill: palette.cardBg,
          border: palette.borderSubtle,
          isJuzStart: isJuzStart,
        ),
        child: Padding(
          padding: EdgeInsets.only(
            top: isJuzStart ? 15 : 17,
            bottom: isJuzStart ? 15 : 5,
            left: 6,
            right: 6,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final line in lines)
                  SizedBox(
                    width: double.infinity,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        line,
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 8.5,
                          height: 1.1,
                          fontWeight: FontWeight.w600,
                          color: palette.ink,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RubBadgePainter extends CustomPainter {
  final Color accent;
  final Color fill;
  final Color border;
  final bool isJuzStart;

  _RubBadgePainter({
    required this.accent,
    required this.fill,
    required this.border,
    required this.isJuzStart,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final bodyTop = 14.0;
    final bodyBottom = isJuzStart ? h - 14.0 : h - 2.0;

    final fillPaint = Paint()
      ..color = fill
      ..style = PaintingStyle.fill;
    final accentFill = Paint()
      ..color = accent.withValues(alpha: 0.16)
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final petalPaint = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    final innerStroke = Paint()
      ..color = border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    // Top ornamental dome/crest.
    _drawCrest(
      canvas,
      w,
      bodyTop,
      fillPaint: accentFill,
      strokePaint: strokePaint,
      petalPaint: petalPaint,
    );

    // Bottom crest for Juz start (matches traditional Mushaf Juz/Hizb marker).
    if (isJuzStart) {
      canvas.save();
      canvas.translate(0, h);
      canvas.scale(1, -1);
      _drawCrest(
        canvas,
        w,
        bodyTop,
        fillPaint: accentFill,
        strokePaint: strokePaint,
        petalPaint: petalPaint,
      );
      canvas.restore();
    }

    // Main rectangular/rounded body.
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(3, bodyTop, w - 3, bodyBottom),
      Radius.circular(isJuzStart ? 8 : 3),
    );
    canvas.drawRRect(bodyRect, fillPaint);
    canvas.drawRRect(bodyRect, strokePaint);

    final innerRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(5.2, bodyTop + 2.2, w - 5.2, bodyBottom - 2.2),
      Radius.circular(isJuzStart ? 6 : 2),
    );
    canvas.drawRRect(innerRect, innerStroke);
  }

  void _drawCrest(
    Canvas canvas,
    double w,
    double baseY, {
    required Paint fillPaint,
    required Paint strokePaint,
    required Paint petalPaint,
  }) {
    final path = Path()
      ..moveTo(3, baseY)
      ..quadraticBezierTo(w * 0.2, baseY - 6, w * 0.5, 1.5)
      ..quadraticBezierTo(w * 0.8, baseY - 6, w - 3, baseY)
      ..close();
    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, strokePaint);

    // Small inner petal motif.
    final petal = Path()
      ..moveTo(w * 0.5, 4.5)
      ..quadraticBezierTo(w * 0.34, baseY - 4, w * 0.5, baseY - 1.5)
      ..quadraticBezierTo(w * 0.66, baseY - 4, w * 0.5, 4.5)
      ..close();
    canvas.drawPath(petal, petalPaint);
  }

  @override
  bool shouldRepaint(covariant _RubBadgePainter oldDelegate) =>
      accent != oldDelegate.accent ||
      fill != oldDelegate.fill ||
      border != oldDelegate.border ||
      isJuzStart != oldDelegate.isJuzStart;
}
