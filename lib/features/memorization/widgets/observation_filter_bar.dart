import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/theme/app_colors.dart';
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

  Future<void> _openSurahPicker(BuildContext context) async {
    final onSurah = onSelectSurah;
    if (onSurah == null) return;
    final surahIds = surahCounts.keys.toList()..sort();

    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppColors.paperBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              const Text(
                'تصفية حسب السورة',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  children: [
                    ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      tileColor: selectedSurah == null
                          ? AppColors.accentGreen.withValues(alpha: 0.14)
                          : null,
                      title: const Text(
                        'كل السور',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                      onTap: () => Navigator.of(ctx).pop(0),
                    ),
                    for (final id in surahIds)
                      ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        tileColor: selectedSurah == id
                            ? AppColors.accentGreen.withValues(alpha: 0.14)
                            : null,
                        title: Text(
                          '${convertToArabicNumber('$id')}. ${getSurahNameArabic(id)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                        trailing: Text(
                          convertToArabicNumber('${surahCounts[id]}'),
                          style: const TextStyle(
                            color: AppColors.accentGreen,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onTap: () => Navigator.of(ctx).pop(id),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null) return;
    onSurah(picked == 0 ? null : picked);
  }

  @override
  Widget build(BuildContext context) {
    final hasSurahFilter = onSelectSurah != null;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          if (hasSurahFilter && selectedSurah != null) ...[
            InputChip(
              label: Text(
                getSurahNameArabic(selectedSurah!),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              backgroundColor: AppColors.accentGreen.withValues(alpha: 0.16),
              deleteIcon: const Icon(Icons.close, size: 16),
              deleteIconColor: AppColors.ink,
              side: const BorderSide(color: AppColors.accentGreen),
              onPressed: () => _openSurahPicker(context),
              onDeleted: () => onSelectSurah!(null),
            ),
            const SizedBox(width: 8),
          ] else if (hasSurahFilter && surahCounts.isNotEmpty) ...[
            ActionChip(
              avatar: const Icon(
                Icons.keyboard_arrow_down,
                size: 18,
                color: AppColors.ink,
              ),
              label: const Text(
                'السورة',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
              backgroundColor: AppColors.cardBg,
              side: const BorderSide(color: AppColors.borderSubtle),
              onPressed: () => _openSurahPicker(context),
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
