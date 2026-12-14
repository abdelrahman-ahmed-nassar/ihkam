import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../../core/quran/quran_metadata.dart';
import '../../../../core/theme/app_colors.dart';
import '../../models/analytics_summary.dart';
import 'type_stacked_bar.dart';

class WeakestPagesSection extends StatelessWidget {
  final List<PageStat> pages;
  final ValueChanged<int> onJumpToPage;

  const WeakestPagesSection({
    super.key,
    required this.pages,
    required this.onJumpToPage,
  });

  @override
  Widget build(BuildContext context) {
    if (pages.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'أكثر الصفحات مواضع مراجعة',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 10),
        ...pages.map((p) {
          final surahName =
              getSurahNameArabic(pageMeta(p.pageNumber).startSurah);
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: AppColors.cardBg,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => onJumpToPage(p.pageNumber),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(
                            'صفحة ${convertToArabicNumber('${p.pageNumber}')}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              surahName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.mutedInk,
                              ),
                            ),
                          ),
                          Text(
                            convertToArabicNumber('${p.totalCount}'),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.accentGreen,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      TypeStackedBar(byType: p.byType, height: 6),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}
