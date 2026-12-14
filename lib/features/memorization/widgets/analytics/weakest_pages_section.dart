import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../../core/quran/quran_metadata.dart';
import '../../../../core/theme/app_colors.dart';
import '../../models/analytics_summary.dart';
import 'analytics_stat_card.dart';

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
        Text(
          'أكثر الصفحات مواضع مراجعة',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.of(context).ink,
          ),
        ),
        const SizedBox(height: 10),
        ...pages.map((p) {
          final surahName =
              getSurahNameArabic(pageMeta(p.pageNumber).startSurah);
          return AnalyticsStatCard(
            title: 'صفحة ${convertToArabicNumber('${p.pageNumber}')}',
            subtitle: surahName,
            metricLabel: convertToArabicNumber('${p.totalCount}'),
            byType: p.byType,
            onTap: () => onJumpToPage(p.pageNumber),
          );
        }),
      ],
    );
  }
}
