import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/arabic_search.dart';
import 'index_auto_scroll.dart';

class PageIndexTab extends StatefulWidget {
  final String query;
  final int currentPage;
  final ValueChanged<int> onSelectPage;

  const PageIndexTab({
    super.key,
    required this.query,
    required this.currentPage,
    required this.onSelectPage,
  });

  @override
  State<PageIndexTab> createState() => _PageIndexTabState();
}

class _PageIndexTabState extends State<PageIndexTab> {
  final IndexAutoScrollHelper _autoScroll = IndexAutoScrollHelper();

  @override
  void dispose() {
    _autoScroll.dispose();
    super.dispose();
  }

  double _computeInitialOffset({
    required int activeIndex,
    required int totalItems,
    required BoxConstraints constraints,
  }) {
    const crossAxisCount = 3;
    const horizontalPadding = 40.0;
    const topPadding = 8.0;
    const bottomPadding = 20.0;
    const crossAxisSpacing = 18.0;
    const mainAxisSpacing = 14.0;
    const childAspectRatio = 1.55;

    final tileWidth =
        (constraints.maxWidth -
            horizontalPadding -
            (crossAxisCount - 1) * crossAxisSpacing) /
        crossAxisCount;
    final tileHeight = tileWidth / childAspectRatio;
    final activeRow = activeIndex ~/ crossAxisCount;
    final totalRows = (totalItems + crossAxisCount - 1) ~/ crossAxisCount;
    final totalHeight =
        topPadding +
        bottomPadding +
        totalRows * tileHeight +
        math.max(0, totalRows - 1) * mainAxisSpacing;
    final maxExtent = math.max(0.0, totalHeight - constraints.maxHeight);
    final activeTop = topPadding + activeRow * (tileHeight + mainAxisSpacing);
    final target = activeTop - (constraints.maxHeight - tileHeight) * 0.3;
    return target.clamp(0.0, maxExtent);
  }

  @override
  Widget build(BuildContext context) {
    final normalizedQuery = normalizeArabicForSearch(widget.query);
    final pages = <int>[];
    for (var p = 1; p <= totalPagesCount; p++) {
      if (normalizedQuery.isEmpty || '$p'.contains(normalizedQuery)) {
        pages.add(p);
      }
    }

    final activeIndex = pages.indexOf(widget.currentPage);

    return LayoutBuilder(
      builder: (context, constraints) {
        final controller = _autoScroll.controllerFor(
          shouldAutoScroll: normalizedQuery.isEmpty && activeIndex >= 3,
          computeInitialOffset: () => _computeInitialOffset(
            activeIndex: activeIndex,
            totalItems: pages.length,
            constraints: constraints,
          ),
        );

        return GridView.builder(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 14,
            crossAxisSpacing: 18,
            childAspectRatio: 1.55,
          ),
          itemCount: pages.length,
          itemBuilder: (context, index) {
            final page = pages[index];
            final isActive = page == widget.currentPage;
            return _PageBookTile(
              key: isActive ? _autoScroll.activeKey : null,
              page: page,
              isActive: isActive,
              onTap: () => widget.onSelectPage(page),
            );
          },
        );
      },
    );
  }
}

class _PageBookTile extends StatelessWidget {
  final int page;
  final bool isActive;
  final VoidCallback onTap;

  const _PageBookTile({
    super.key,
    required this.page,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final isOdd = page.isOdd;
    final pageLabel = convertToArabicNumber('$page');

    Widget half({required bool filled}) {
      return Expanded(
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: filled ? palette.accentGreen : palette.paperBg,
            border: Border.all(
              color: isActive ? palette.ink : palette.accentGreen,
              width: isActive ? 1.8 : 1.2,
            ),
          ),
          child: filled
              ? Text(
                  pageLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                )
              : null,
        ),
      );
    }

    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            half(filled: isOdd),
            half(filled: !isOdd),
          ],
        ),
      ),
    );
  }
}
