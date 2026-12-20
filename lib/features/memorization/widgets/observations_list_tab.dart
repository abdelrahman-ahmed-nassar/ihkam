import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_controller.dart';
import '../../../core/utils/arabic_search.dart';
import '../../mushaf/models/word_selection_mode.dart';
import '../models/memorization_observation.dart';
import '../utils/observation_text_helper.dart';
import 'observation_filter_bar.dart';

class ObservationsListTab extends StatelessWidget {
  final String query;
  final bool loading;
  final List<MemorizationObservation> observations;
  final Map<int, ({String qcf, String normalizedSearchText})> snippetsById;
  final Map<int, int> surahCounts;
  final ObservationType? selectedType;
  final int? selectedSurah;
  final bool? masteryFilter;
  final ValueChanged<ObservationType?> onSelectType;
  final ValueChanged<int?> onSelectSurah;
  final ValueChanged<bool?>? onSelectMastery;
  final ValueChanged<int> onSelectPage;
  final ValueChanged<MemorizationObservation> onDeleteObservation;
  final ValueChanged<MemorizationObservation>? onIncrementRepeat;
  final ValueChanged<MemorizationObservation>? onToggleMastered;

  const ObservationsListTab({
    super.key,
    required this.query,
    required this.loading,
    required this.observations,
    required this.snippetsById,
    required this.surahCounts,
    required this.selectedType,
    required this.selectedSurah,
    this.masteryFilter,
    required this.onSelectType,
    required this.onSelectSurah,
    this.onSelectMastery,
    required this.onSelectPage,
    required this.onDeleteObservation,
    this.onIncrementRepeat,
    this.onToggleMastered,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    if (loading) {
      return Center(
        child: CircularProgressIndicator(color: palette.accentGreen),
      );
    }

    final normalizedQuery = normalizeArabicForSearch(query);
    final filtered = observations.where((o) {
      if (masteryFilter != null && o.isMastered != masteryFilter) {
        return false;
      }
      if (selectedSurah != null && o.start.surah != selectedSurah) {
        return false;
      }
      if (selectedType != null && o.type != selectedType) {
        return false;
      }
      if (normalizedQuery.isEmpty) return true;
      final search = snippetsById[o.id]?.normalizedSearchText ??
          normalizeArabicForSearch(extractObservationSearchText(o));
      final note = normalizeArabicForSearch(o.note ?? '');
      return search.contains(normalizedQuery) || note.contains(normalizedQuery);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ObservationFilterBar(
          selectedType: selectedType,
          onSelectType: onSelectType,
          selectedSurah: selectedSurah,
          surahCounts: surahCounts,
          onSelectSurah: onSelectSurah,
        ),
        if (onSelectMastery != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Row(
              children: [
                _MasteryChip(
                  label: 'قيد المراجعة',
                  selected: masteryFilter == false,
                  onTap: () => onSelectMastery!(
                    masteryFilter == false ? null : false,
                  ),
                ),
                const SizedBox(width: 6),
                _MasteryChip(
                  label: 'تم إتقانها',
                  selected: masteryFilter == true,
                  onTap: () => onSelectMastery!(
                    masteryFilter == true ? null : true,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      observations.isEmpty
                          ? (AppThemeController.maybeOf(context)
                                      ?.wordSelectionMode ==
                                  WordSelectionMode.longPress
                              ? 'لا توجد مواضع محفوظة بعد.\nاضغط مطولاً واسحب على الكلمات لتسجيل خطأ أو ملاحظة.'
                              : 'لا توجد مواضع محفوظة بعد.\nاضغط على أي كلمة في المصحف لتحديدها وتسجيل خطأ أو ملاحظة.')
                          : 'لا توجد نتائج مطابقة للتصفية الحالية.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: palette.mutedInk,
                        fontSize: 15,
                        height: 1.6,
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final obs = filtered[index];
                    return _ObservationListTile(
                      observation: obs,
                      qcfSnippet: snippetsById[obs.id]?.qcf ?? '',
                      onTap: () => onSelectPage(obs.pageNumber),
                      onDelete: () => onDeleteObservation(obs),
                      onIncrementRepeat: onIncrementRepeat != null
                          ? () => onIncrementRepeat!(obs)
                          : null,
                      onToggleMastered: onToggleMastered != null
                          ? () => onToggleMastered!(obs)
                          : null,
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _ObservationListTile extends StatelessWidget {
  final MemorizationObservation observation;
  final String qcfSnippet;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback? onIncrementRepeat;
  final VoidCallback? onToggleMastered;

  const _ObservationListTile({
    required this.observation,
    required this.qcfSnippet,
    required this.onTap,
    required this.onDelete,
    this.onIncrementRepeat,
    this.onToggleMastered,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final surahName = getSurahNameArabic(observation.start.surah);
    final verseLabel = convertToArabicNumber('${observation.start.verse}');
    final pageLabel = convertToArabicNumber('${observation.pageNumber}');

    return Material(
      color: palette.cardBg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: observation.type.gradedMarkerColor(
                              observation.repeatCount,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            observation.repeatCount > 1
                                ? '${observation.type.labelAr} • ×${observation.repeatCount}'
                                : observation.type.labelAr,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: palette.ink,
                            ),
                          ),
                        ),
                        if (observation.isMastered) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: palette.accentGreen.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'متقن',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: palette.accentGreen,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '$surahName • آية $verseLabel',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: palette.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (qcfSnippet.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        qcfSnippet,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: qcfPageFont(observation.pageNumber),
                          package: 'qcf_quran',
                          fontSize: 20,
                          color: palette.ink,
                          height: 1.5,
                        ),
                      ),
                    ],
                    if (observation.note != null &&
                        observation.note!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.notes_rounded,
                            size: 14,
                            color: palette.accentGreen,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              observation.note!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: palette.ink,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                pageLabel,
                style: TextStyle(
                  fontSize: 13,
                  color: palette.mutedInk,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (onIncrementRepeat != null)
                IconButton(
                  icon: Text(
                    '+١',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: palette.ink,
                    ),
                  ),
                  tooltip: 'تسجيل تكرار',
                  visualDensity: VisualDensity.compact,
                  onPressed: onIncrementRepeat,
                ),
              if (onToggleMastered != null)
                IconButton(
                  icon: Icon(
                    observation.isMastered
                        ? Icons.check_circle
                        : Icons.check_circle_outline,
                    size: 20,
                    color: observation.isMastered
                        ? palette.accentGreen
                        : palette.mutedInk,
                  ),
                  tooltip: observation.isMastered
                      ? 'إعادة للمراجعة'
                      : 'تم الإتقان',
                  visualDensity: VisualDensity.compact,
                  onPressed: onToggleMastered,
                ),
              IconButton(
                icon: Icon(
                  Icons.delete_outline,
                  size: 20,
                  color: palette.mutedInk,
                ),
                tooltip: 'حذف الموضع',
                visualDensity: VisualDensity.compact,
                onPressed: onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MasteryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _MasteryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? palette.accentGreen : palette.cardBg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? palette.accentGreen : palette.borderSubtle,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : palette.ink,
          ),
        ),
      ),
    );
  }
}
