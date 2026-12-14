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
    final palette = AppColors.of(context);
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
            palette,
            'الكل',
            selectedType == null,
            palette.accentGreen,
            () => onSelectType(null),
          ),
          for (final type in ObservationType.values) ...[
            const SizedBox(width: 6),
            _typeChip(
              palette,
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
    AppPalette palette,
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
          color: selected ? Colors.white : palette.ink,
        ),
      ),
      selected: selected,
      selectedColor: color,
      backgroundColor: palette.cardBg,
      showCheckmark: false,
      side: BorderSide(color: selected ? color : palette.borderSubtle),
      onSelected: (_) => onTap(),
    );
  }
}
