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
                label: 'الآيات',
                value: convertToArabicNumber('${summary.affectedAyahs}'),
              ),
              _KpiTile(
                label: 'الصفحات',
                value: convertToArabicNumber('${summary.affectedPages}'),
              ),
            ],
          ),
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
