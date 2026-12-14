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
    final palette = AppColors.of(context);

    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: palette.paperBg,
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
              Text(
                'تصفية حسب السورة',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: palette.ink,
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
                          ? palette.accentGreen.withValues(alpha: 0.14)
                          : null,
                      title: Text(
                        'كل السور',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: palette.ink,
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
                            ? palette.accentGreen.withValues(alpha: 0.14)
                            : null,
                        title: Text(
                          '${convertToArabicNumber('$id')}. ${getSurahNameArabic(id)}',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: palette.ink,
                          ),
                        ),
                        trailing: Text(
                          convertToArabicNumber('${surahCounts[id]}'),
                          style: TextStyle(
                            color: palette.accentGreen,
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
    final palette = AppColors.of(context);
    if (selectedSurah != null) {
      return InputChip(
        label: Text(
          getSurahNameArabic(selectedSurah!),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: palette.ink,
          ),
        ),
        backgroundColor: palette.accentGreen.withValues(alpha: 0.16),
        deleteIcon: const Icon(Icons.close, size: 16),
        deleteIconColor: palette.ink,
        side: BorderSide(color: palette.accentGreen),
        onPressed: () => _openSurahPicker(context),
        onDeleted: () => onSelectSurah(null),
      );
    }

    if (surahCounts.isEmpty) {
      return const SizedBox.shrink();
    }

    return ActionChip(
      avatar: Icon(
        Icons.keyboard_arrow_down,
        size: 18,
        color: palette.ink,
      ),
      label: Text(
        'السورة',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: palette.ink,
        ),
      ),
      backgroundColor: palette.cardBg,
      side: BorderSide(color: palette.borderSubtle),
      onPressed: () => _openSurahPicker(context),
    );
  }
}
