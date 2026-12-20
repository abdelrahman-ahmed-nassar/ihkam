import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../../core/quran/quran_metadata.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/arabic_search.dart';
import 'index_auto_scroll.dart';

class RubIndexTab extends StatefulWidget {
  final String query;
  final int currentRub;
  final ValueChanged<int> onSelectPage;

  const RubIndexTab({
    super.key,
    required this.query,
    required this.currentRub,
    required this.onSelectPage,
  });

  @override
  State<RubIndexTab> createState() => _RubIndexTabState();
}

class _RubIndexTabState extends State<RubIndexTab> {
  final IndexAutoScrollHelper _autoScroll = IndexAutoScrollHelper();

  static final List<_RubDisplayItem> _allItems = rubMetadata
      .map(
        (rub) => _RubDisplayItem(
          meta: rub,
          openingText: rub.openingText,
          surahName: surahMetadata[rub.surah - 1].nameAr,
          normalizedSearchText: rub.searchKey,
        ),
      )
      .toList(growable: false);

  @override
  void dispose() {
    _autoScroll.dispose();
    super.dispose();
  }

  double _computeInitialOffset(
    BuildContext context, {
    required List<int> juzIds,
    required Map<int, List<_RubDisplayItem>> groups,
    required double viewportHeight,
  }) {
    final headerHeight =
        16.0 +
        measureIndexTextHeight(
          context,
          sampleText: 'الجزء ٣٠',
          fontSize: 13,
          fontWeight: FontWeight.w600,
        );
    final openingHeight = measureIndexTextHeight(
      context,
      sampleText: 'بِسْمِ اللَّهِ',
      fontSize: 17,
      height: 1.4,
    );
    final subtitleHeight = measureIndexTextHeight(
      context,
      sampleText: 'البقرة: ١ - الصفحة ٢',
      fontSize: 13,
    );
    final rowHeight = 24.0 + openingHeight + 2.0 + subtitleHeight;

    var offset = 4.0;
    for (var g = 0; g < juzIds.length; g++) {
      final items = groups[juzIds[g]]!;
      final activeInGroup = items.indexWhere(
        (item) => item.meta.id == widget.currentRub,
      );
      if (activeInGroup != -1) {
        if (g == 0 && activeInGroup == 0) return 0.0;
        offset += 1.0 + headerHeight + activeInGroup * (rowHeight + 1.0);
        return offset - (viewportHeight - rowHeight) * 0.3;
      }
      final groupHeight =
          2.0 +
          headerHeight +
          items.length * rowHeight +
          math.max(0, items.length - 1) * 1.0;
      offset += groupHeight + 12.0;
    }
    return 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final normalizedQuery = normalizeArabicForSearch(widget.query);

    final filtered = normalizedQuery.isEmpty
        ? _allItems
        : _allItems
            .where((item) => item.normalizedSearchText.contains(normalizedQuery))
            .toList();

    if (filtered.isEmpty) {
      return Center(
        child: Text(
          'لا توجد نتائج',
          style: TextStyle(color: palette.mutedInk, fontSize: 15),
        ),
      );
    }

    // Group filtered rubs by juzId preserving order.
    final groups = <int, List<_RubDisplayItem>>{};
    for (final item in filtered) {
      groups.putIfAbsent(item.meta.juzId, () => []).add(item);
    }
    final juzIds = groups.keys.toList(growable: false);

    return LayoutBuilder(
      builder: (context, constraints) {
        final controller = _autoScroll.controllerFor(
          shouldAutoScroll:
              normalizedQuery.isEmpty && widget.currentRub > 1,
          computeInitialOffset: () => _computeInitialOffset(
            context,
            juzIds: juzIds,
            groups: groups,
            viewportHeight: constraints.maxHeight,
          ),
        );

        return ListView.separated(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          itemCount: juzIds.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, groupIndex) {
            final juzId = juzIds[groupIndex];
            final items = groups[juzId]!;
            return Container(
              decoration: BoxDecoration(
                color: palette.cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: palette.borderSubtle),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Text(
                      'الجزء ${convertToArabicNumber('$juzId')}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        thickness: 1,
                        indent: 16,
                        endIndent: 16,
                        color: palette.borderSubtle,
                      ),
                    _RubRowTile(
                      key: items[i].meta.id == widget.currentRub
                          ? _autoScroll.activeKey
                          : null,
                      item: items[i],
                      isActive: items[i].meta.id == widget.currentRub,
                      onTap: () => widget.onSelectPage(items[i].meta.startPage),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _RubDisplayItem {
  final RubMeta meta;
  final String openingText;
  final String surahName;
  final String normalizedSearchText;

  const _RubDisplayItem({
    required this.meta,
    required this.openingText,
    required this.surahName,
    required this.normalizedSearchText,
  });
}

class _RubRowTile extends StatelessWidget {
  final _RubDisplayItem item;
  final bool isActive;
  final VoidCallback onTap;

  const _RubRowTile({
    super.key,
    required this.item,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final meta = item.meta;
    final indicatorColor =
        isActive ? palette.accentGreen : palette.verseNumberColor;
    final subtitle =
        '${item.surahName}: ${convertToArabicNumber('${meta.ayah}')} - الصفحة ${convertToArabicNumber('${meta.startPage}')}';

    return Material(
      color: isActive
          ? palette.accentGreen.withValues(alpha: 0.08)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              _HizbFractionBadge(
                hizbId: meta.hizbId,
                rubInHizb: meta.rubInHizb,
                color: indicatorColor,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.openingText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight:
                            isActive ? FontWeight.w700 : FontWeight.w500,
                        color: palette.ink,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: palette.mutedInk,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HizbFractionBadge extends StatelessWidget {
  final int hizbId;
  final int rubInHizb;
  final Color color;

  const _HizbFractionBadge({
    required this.hizbId,
    required this.rubInHizb,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    if (rubInHizb == 1) {
      return Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 1.8),
        ),
        child: Text(
          convertToArabicNumber('$hizbId'),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: color,
            height: 1.1,
          ),
        ),
      );
    }

    return SizedBox(
      width: 32,
      height: 32,
      child: CustomPaint(
        painter: _FractionCirclePainter(
          quarters: rubInHizb - 1,
          color: color,
        ),
      ),
    );
  }
}

class _FractionCirclePainter extends CustomPainter {
  final int quarters; // 1, 2, or 3
  final Color color;

  const _FractionCirclePainter({
    required this.quarters,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const strokeWidth = 1.8;
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, strokePaint);

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final innerRect = Rect.fromCircle(center: center, radius: radius - 2.2);
    canvas.drawArc(
      innerRect,
      -math.pi / 2,
      quarters * (math.pi / 2),
      true,
      fillPaint,
    );
  }

  @override
  bool shouldRepaint(_FractionCirclePainter oldDelegate) =>
      oldDelegate.quarters != quarters || oldDelegate.color != color;
}
