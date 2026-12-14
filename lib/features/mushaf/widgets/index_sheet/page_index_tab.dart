import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/arabic_search.dart';

class PageIndexTab extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final normalizedQuery = normalizeArabicForSearch(query);
    final pages = <int>[];
    for (var p = 1; p <= totalPagesCount; p++) {
      if (normalizedQuery.isEmpty || '$p'.contains(normalizedQuery)) {
        pages.add(p);
      }
    }

    return GridView.builder(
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
        return _PageBookTile(
          page: page,
          isActive: page == currentPage,
          onTap: () => onSelectPage(page),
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
