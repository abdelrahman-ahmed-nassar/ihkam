import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/surah_filter_chip.dart';
import '../models/observation_type.dart';

/// Shared horizontal filter bar for [ObservationType] chips and an optional
/// Surah picker chip.
class ObservationFilterBar extends StatelessWidget {
  final ObservationType? selectedType;
  final ValueChanged<ObservationType?> onSelectType;
  final int? selectedSurah;
  final Map<int, int> surahCounts;
  final ValueChanged<int?>? onSelectSurah;

  const ObservationFilterBar({
    super.key,
    required this.selectedType,
    required this.onSelectType,
    this.selectedSurah,
    this.surahCounts = const {},
    this.onSelectSurah,
  });

  @override
  Widget build(BuildContext context) {
    final hasSurahFilter =
        onSelectSurah != null && (selectedSurah != null || surahCounts.isNotEmpty);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          if (hasSurahFilter) ...[
            SurahFilterChip(
              selectedSurah: selectedSurah,
              surahCounts: surahCounts,
              onSelectSurah: onSelectSurah!,
            ),
            const SizedBox(width: 8),
          ],
          _typeChip(
            'الكل',
            selectedType == null,
            AppColors.accentGreen,
            () => onSelectType(null),
          ),
          for (final type in ObservationType.values) ...[
            const SizedBox(width: 6),
            _typeChip(
              type.labelAr,
              selectedType == type,
              type.swatchColor,
              () => onSelectType(selectedType == type ? null : type),
            ),
          ],
        ],
      ),
    );
  }

  Widget _typeChip(
    String label,
    bool selected,
    Color color,
    VoidCallback onTap,
  ) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? Colors.white : AppColors.ink,
        ),
      ),
      selected: selected,
      selectedColor: color,
      backgroundColor: AppColors.cardBg,
      showCheckmark: false,
      side: BorderSide(color: selected ? color : AppColors.borderSubtle),
      onSelected: (_) => onTap(),
    );
  }
}
