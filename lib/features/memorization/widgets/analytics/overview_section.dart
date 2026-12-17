import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../../core/theme/app_colors.dart';
import '../../models/analytics_summary.dart';
import '../../models/observation_type.dart';
import 'type_stacked_bar.dart';

class OverviewSection extends StatelessWidget {
  final AnalyticsSummary summary;

  const OverviewSection({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _KpiTile(
                label: 'مواضع الإحكام',
                value: convertToArabicNumber('${summary.totalObservations}'),
              ),
              _KpiTile(
                label: 'تم إتقانها',
                value: convertToArabicNumber('${summary.masteredCount}'),
              ),
              _KpiTile(
                label: 'الآيات',
                value: convertToArabicNumber('${summary.affectedAyahs}'),
              ),
              _KpiTile(
                label: 'الصفحات',
                value: convertToArabicNumber('${summary.affectedPages}'),
              ),
            ],
          ),
          if (summary.totalObservations > 0) ...[
            const SizedBox(height: 12),
            _MasteryProgressRow(
              mastered: summary.masteredCount,
              total: summary.totalObservations,
              palette: palette,
            ),
          ],
          const SizedBox(height: 14),
          TypeStackedBar(byType: summary.byType, height: 10),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: ObservationType.values.map((type) {
              final count = summary.byType[type] ?? 0;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: type.swatchColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${type.labelAr}: ${convertToArabicNumber('$count')}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _MasteryProgressRow extends StatelessWidget {
  final int mastered;
  final int total;
  final AppPalette palette;

  const _MasteryProgressRow({
    required this.mastered,
    required this.total,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final ratio = total > 0 ? (mastered / total).clamp(0.0, 1.0) : 0.0;
    final pct = (ratio * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'نسبة الإتقان',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: palette.mutedInk,
              ),
            ),
            Text(
              '${convertToArabicNumber('$pct')}٪ (${convertToArabicNumber('$mastered')} / ${convertToArabicNumber('$total')})',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: palette.accentGreen,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 7,
            backgroundColor: palette.borderSubtle,
            valueColor: AlwaysStoppedAnimation<Color>(palette.accentGreen),
          ),
        ),
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  final String label;
  final String value;

  const _KpiTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: palette.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: palette.mutedInk,
            ),
          ),
        ],
      ),
    );
  }
}
