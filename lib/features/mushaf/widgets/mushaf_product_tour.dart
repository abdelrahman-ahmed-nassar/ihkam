import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/app_colors.dart';
import '../models/word_selection_mode.dart';

/// A single step in the [MushafProductTour] spotlight walkthrough.
class TourStep {
  final GlobalKey targetKey;
  final String title;
  final String description;
  final IconData icon;
  final EdgeInsets highlightPadding;
  final double highlightRadius;

  /// When true, highlights a centered focal region inside a large target
  /// (such as the Mushaf page body) instead of the entire widget bounds.
  final bool highlightCenterRegion;

  /// Optional callback returning an exact global screen [Rect] to spotlight
  /// (falling back to [targetKey] bounds when `null` is returned).
  final Rect? Function()? spotlightRectResolver;

  const TourStep({
    required this.targetKey,
    required this.title,
    required this.description,
    required this.icon,
    this.highlightPadding = const EdgeInsets.all(6),
    this.highlightRadius = 10,
    this.highlightCenterRegion = false,
    this.spotlightRectResolver,
  });
}

/// Interactive spotlight product tour shown over [QuranPage] on first launch
/// or when replayed from the navigation drawer.
class MushafProductTour {
  static const tourCompletedKey = 'mushaf_tour_completed';

  static Future<bool> hasCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(tourCompletedKey) ?? false;
  }

  static Future<void> markCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(tourCompletedKey, true);
  }

  /// Builds the default walkthrough steps for [QuranPage].
  static List<TourStep> buildQuranPageSteps({
    required GlobalKey indexBarKey,
    required GlobalKey menuKey,
    required GlobalKey bookmarkKey,
    required GlobalKey mushafBodyKey,
    WordSelectionMode selectionMode = WordSelectionMode.tapHandles,
    Rect? Function()? ayahNumberRectResolver,
    Rect? Function()? wordPhraseRectResolver,
  }) =>
      [
        TourStep(
          targetKey: indexBarKey,
          icon: Icons.menu_book_outlined,
          title: 'الفهرس والانتقال السريع',
          description:
              'اضغط على اسم السورة أو رقم الصفحة أو الجزء لفتح الفهرس، البحث في الآيات، والانتقال السريع.',
          highlightPadding:
              const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          highlightRadius: 10,
        ),
        TourStep(
          targetKey: menuKey,
          icon: Icons.menu_rounded,
          title: 'القائمة والأدوات',
          description:
              'من هنا يمكنك الوصول إلى الفهرس، جلسات المراجعة، مواضع الإحكام، المتشابهات، التدبر، والإحصائيات.',
          highlightPadding: const EdgeInsets.all(6),
          highlightRadius: 10,
        ),
        TourStep(
          targetKey: bookmarkKey,
          icon: Icons.bookmark_outline_rounded,
          title: 'العلامات المرجعية والصفحة',
          description:
              'يعرض رقم الصفحة داخل الجزء وموضعها في المصحف، واضغط عليه لحفظ الصفحة في العلامات المرجعية.',
          highlightPadding: const EdgeInsets.all(6),
          highlightRadius: 10,
        ),
        TourStep(
          targetKey: mushafBodyKey,
          icon: Icons.touch_app_outlined,
          title: 'التفاعل مع الآية',
          description:
              'اضغط على رقم الآية (۝) لعرض التفسير، المتشابهات، التدبر، ومواضع الإحكام المرتبطة بها.',
          highlightCenterRegion: true,
          highlightRadius: 999,
          spotlightRectResolver: ayahNumberRectResolver,
        ),
        TourStep(
          targetKey: mushafBodyKey,
          icon: Icons.gesture_rounded,
          title: 'تسجيل موضع إحكام',
          description: selectionMode == WordSelectionMode.tapHandles
              ? 'اضغط على أي كلمة لتحديدها وسحب المقابض، ثم اختر نوع الموضع من الشريط العائم مباشرة.'
              : 'اضغط مطولاً واسحب على الكلمات لتحديد موضع إحكام وتسجيل ملاحظتك لمتابعتها في المراجعة.',
          highlightCenterRegion: true,
          highlightRadius: 12,
          spotlightRectResolver: wordPhraseRectResolver,
        ),
      ];

  /// Displays the tour overlay and returns the [OverlayEntry] so the caller
  /// can remove it on dispose if still active.
  static OverlayEntry? show({
    required BuildContext context,
    required List<TourStep> steps,
    VoidCallback? onComplete,
  }) {
    if (steps.isEmpty) return null;
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return null;

    late final OverlayEntry entry;
    void finish() {
      if (entry.mounted) {
        entry.remove();
      }
      markCompleted();
      onComplete?.call();
    }

    entry = OverlayEntry(
      builder: (_) => _ProductTourOverlay(
        steps: steps,
        onFinish: finish,
      ),
    );
    overlay.insert(entry);
    return entry;
  }
}

class _ProductTourOverlay extends StatefulWidget {
  final List<TourStep> steps;
  final VoidCallback onFinish;

  const _ProductTourOverlay({
    required this.steps,
    required this.onFinish,
  });

  @override
  State<_ProductTourOverlay> createState() => _ProductTourOverlayState();
}

class _ProductTourOverlayState extends State<_ProductTourOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fadeController;
  int _currentIndex = 0;
  Rect? _spotlightRect;
  Size? _lastScreenSize;
  bool _postFrameScheduled = false;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..forward();
    _scheduleSpotlightResolution();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  bool _closing = false;

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    await _fadeController.reverse();
    widget.onFinish();
  }

  void _scheduleSpotlightResolution() {
    if (_postFrameScheduled) return;
    _postFrameScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _postFrameScheduled = false;
      if (!mounted) return;
      final screenSize = MediaQuery.sizeOf(context);
      final resolved = _resolveSpotlightRect(
        widget.steps[_currentIndex],
        screenSize,
      );
      if (resolved != _spotlightRect || _lastScreenSize != screenSize) {
        setState(() {
          _spotlightRect = resolved;
          _lastScreenSize = screenSize;
        });
      }
    });
  }

  void _goToStep(int index) {
    final screenSize = MediaQuery.sizeOf(context);
    final resolved = _resolveSpotlightRect(widget.steps[index], screenSize);
    setState(() {
      _currentIndex = index;
      _spotlightRect = resolved;
      _lastScreenSize = screenSize;
    });
    if (resolved == null) {
      _scheduleSpotlightResolution();
    }
  }

  void _next() {
    if (_currentIndex < widget.steps.length - 1) {
      _goToStep(_currentIndex + 1);
    } else {
      _close();
    }
  }

  void _previous() {
    if (_currentIndex > 0) {
      _goToStep(_currentIndex - 1);
    }
  }

  Rect? _resolveSpotlightRect(TourStep step, Size screenSize) {
    final resolved = step.spotlightRectResolver?.call();
    if (resolved != null && !resolved.isEmpty) {
      return resolved.intersect(Offset.zero & screenSize);
    }

    final targetContext = step.targetKey.currentContext;
    if (targetContext == null) return null;
    final renderBox = targetContext.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize || !renderBox.attached) {
      return null;
    }

    final offset = renderBox.localToGlobal(Offset.zero);
    var rect = offset & renderBox.size;

    if (step.highlightCenterRegion) {
      final w = math.min(rect.width - 40, 260.0).clamp(120.0, screenSize.width);
      final h = math.min(rect.height * 0.34, 150.0).clamp(80.0, 180.0);
      rect = Rect.fromCenter(
        center: rect.center,
        width: w,
        height: h,
      );
    } else {
      rect = Rect.fromLTRB(
        rect.left - step.highlightPadding.left,
        rect.top - step.highlightPadding.top,
        rect.right + step.highlightPadding.right,
        rect.bottom + step.highlightPadding.bottom,
      );
    }

    return rect.intersect(Offset.zero & screenSize);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final mq = MediaQuery.of(context);
    final screenSize = mq.size;
    if (_lastScreenSize != screenSize) {
      _scheduleSpotlightResolution();
    }
    final step = widget.steps[_currentIndex];
    final spotlight = _spotlightRect;
    final isLast = _currentIndex == widget.steps.length - 1;

    final showBelow = spotlight == null ||
        spotlight.center.dy < screenSize.height * 0.45;

    final card = _buildTooltipCard(
      palette: palette,
      step: step,
      isLast: isLast,
    );

    return FadeTransition(
      opacity: _fadeController,
      child: Material(
        color: Colors.transparent,
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _next,
                child: CustomPaint(
                  painter: _SpotlightPainter(
                    spotlight: spotlight,
                    radius: step.highlightRadius,
                    borderColor: palette.ink,
                  ),
                ),
              ),
            ),
            if (spotlight == null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 380),
                    child: card,
                  ),
                ),
              )
            else if (showBelow)
              Positioned(
                top: (spotlight.bottom + 14)
                    .clamp(mq.padding.top + 12, screenSize.height - 240),
                left: 16,
                right: 16,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 380),
                    child: card,
                  ),
                ),
              )
            else
              Positioned(
                bottom: (screenSize.height - spotlight.top + 14)
                    .clamp(mq.padding.bottom + 12, screenSize.height - 240),
                left: 16,
                right: 16,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 380),
                    child: card,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTooltipCard({
    required AppPalette palette,
    required TourStep step,
    required bool isLast,
  }) {
    final stepCounter =
        '${convertToArabicNumber('${_currentIndex + 1}')} / ${convertToArabicNumber('${widget.steps.length}')}';

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: palette.ink.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  step.icon,
                  size: 19,
                  color: palette.ink,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  step.title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: palette.ink,
                  ),
                ),
              ),
              Text(
                stepCounter,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: palette.mutedInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            step.description,
            style: TextStyle(
              fontSize: 14,
              height: 1.55,
              color: palette.mutedInk,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < widget.steps.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _currentIndex ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == _currentIndex
                        ? palette.ink
                        : palette.borderSubtle,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              TextButton(
                onPressed: _close,
                style: TextButton.styleFrom(
                  foregroundColor: palette.mutedInk,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: const Text('تخطي'),
              ),
              const Spacer(),
              if (_currentIndex > 0) ...[
                TextButton(
                  onPressed: _previous,
                  style: TextButton.styleFrom(
                    foregroundColor: palette.ink,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  child: const Text('السابق'),
                ),
                const SizedBox(width: 4),
              ],
              FilledButton(
                onPressed: _next,
                style: FilledButton.styleFrom(
                  backgroundColor: palette.ink,
                  foregroundColor: palette.paperBg,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(isLast ? 'تم' : 'التالي'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  final Rect? spotlight;
  final double radius;
  final Color borderColor;

  const _SpotlightPainter({
    required this.spotlight,
    required this.radius,
    required this.borderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final fullRect = Offset.zero & size;
    final bgPaint = Paint()..color = Colors.black.withValues(alpha: 0.64);

    if (spotlight == null || spotlight!.isEmpty) {
      canvas.drawRect(fullRect, bgPaint);
      return;
    }

    final rrect = RRect.fromRectAndRadius(spotlight!, Radius.circular(radius));
    final path = Path.combine(
      PathOperation.difference,
      Path()..addRect(fullRect),
      Path()..addRRect(rrect),
    );
    canvas.drawPath(path, bgPaint);

    final strokePaint = Paint()
      ..color = borderColor.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRRect(rrect, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) {
    return oldDelegate.spotlight != spotlight ||
        oldDelegate.radius != radius ||
        oldDelegate.borderColor != borderColor;
  }
}
