import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../../core/theme/app_colors.dart';
import '../../models/analytics_summary.dart';
import 'type_stacked_bar.dart';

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
        const Text(
          'توزيع الأجزاء',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 10),
        ...juzStats.map((j) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: AppColors.cardBg,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => onJumpToPage(j.startPage),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${convertToArabicNumber('${j.juzId}')}. ${j.nameAr}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          Text(
                            convertToArabicNumber('${j.totalCount}'),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.accentGreen,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      TypeStackedBar(byType: j.byType, height: 6),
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
