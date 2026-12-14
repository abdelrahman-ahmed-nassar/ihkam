import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../theme/app_colors.dart';

/// Unified Surah filter chip (`السورة` / selected Surah with clear button)
/// that opens a modal bottom sheet listing Surahs present in [surahCounts].
class SurahFilterChip extends StatelessWidget {
  final int? selectedSurah;
  final Map<int, int> surahCounts;
  final ValueChanged<int?> onSelectSurah;

  const SurahFilterChip({
    super.key,
    required this.selectedSurah,
    required this.surahCounts,
    required this.onSelectSurah,
  });

  Future<void> _openSurahPicker(BuildContext context) async {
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
    onSelectSurah(picked == 0 ? null : picked);
  }

  @override
  Widget build(BuildContext context) {
    if (selectedSurah != null) {
      return InputChip(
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
        onDeleted: () => onSelectSurah(null),
      );
    }

    if (surahCounts.isEmpty) {
      return const SizedBox.shrink();
    }

    return ActionChip(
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
    );
  }
}
