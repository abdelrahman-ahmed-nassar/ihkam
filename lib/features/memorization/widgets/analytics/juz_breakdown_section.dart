import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../../core/theme/app_colors.dart';
import '../../models/analytics_summary.dart';
import 'analytics_stat_card.dart';

class JuzBreakdownSection extends StatelessWidget {
  final List<JuzStat> juzStats;
  final ValueChanged<int> onJumpToPage;

  const JuzBreakdownSection({
    super.key,
    required this.juzStats,
    required this.onJumpToPage,
  });

  @override
  Widget build(BuildContext context) {
    if (juzStats.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'توزيع الأجزاء',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.of(context).ink,
          ),
        ),
        const SizedBox(height: 10),
        ...juzStats.map((j) {
          return AnalyticsStatCard(
            title: '${convertToArabicNumber('${j.juzId}')}. ${j.nameAr}',
            metricLabel: convertToArabicNumber('${j.totalCount}'),
            byType: j.byType,
            onTap: () => onJumpToPage(j.startPage),
          );
        }),
      ],
    );
  }
}
