import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../models/analytics_summary.dart';
import '../../models/observation_type.dart';

/// Proportional horizontal stacked bar colored by [ObservationType.swatchColor].
class TypeStackedBar extends StatelessWidget {
  final TypeCountMap byType;
  final double height;

  const TypeStackedBar({
    super.key,
    required this.byType,
    this.height = 8,
  });

  @override
  Widget build(BuildContext context) {
    final entries = [
      for (final type in ObservationType.values)
        if ((byType[type] ?? 0) > 0) (type: type, count: byType[type]!),
    ];
    if (entries.isEmpty) {
      return Container(
        height: height,
        decoration: BoxDecoration(
          color: AppColors.of(context).borderSubtle,
          borderRadius: BorderRadius.circular(height / 2),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            for (final e in entries)
              Expanded(
                flex: e.count,
                child: Container(color: e.type.swatchColor),
              ),
          ],
        ),
      ),
    );
  }
}
