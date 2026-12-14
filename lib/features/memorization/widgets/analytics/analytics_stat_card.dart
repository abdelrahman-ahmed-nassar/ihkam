import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../models/analytics_summary.dart';
import 'type_stacked_bar.dart';

/// Shared card layout for Surah, Page, and Juz analytics breakdown rows.
class AnalyticsStatCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String metricLabel;
  final TypeCountMap byType;
  final VoidCallback onTap;

  const AnalyticsStatCard({
    super.key,
    required this.title,
    this.subtitle,
    required this.metricLabel,
    required this.byType,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (subtitle != null) ...[
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: palette.ink,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: palette.mutedInk,
                          ),
                        ),
                      ),
                    ] else
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: palette.ink,
                          ),
                        ),
                      ),
                    Text(
                      metricLabel,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: palette.accentGreen,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TypeStackedBar(byType: byType, height: 6),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
