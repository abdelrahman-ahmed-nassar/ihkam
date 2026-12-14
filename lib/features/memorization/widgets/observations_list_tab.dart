import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/arabic_search.dart';
import '../models/memorization_observation.dart';
import '../utils/observation_text_helper.dart';
import 'observation_filter_bar.dart';

class ObservationsListTab extends StatelessWidget {
  final String query;
  final bool loading;
  final List<MemorizationObservation> observations;
  final Map<int, ({String qcf, String searchText})> snippetsById;
  final ObservationType? selectedType;
  final int? selectedSurah;
  final ValueChanged<ObservationType?> onSelectType;
  final ValueChanged<int?> onSelectSurah;
  final ValueChanged<int> onSelectPage;
  final ValueChanged<MemorizationObservation> onDeleteObservation;

  const ObservationsListTab({
    super.key,
    required this.query,
    required this.loading,
    required this.observations,
    required this.snippetsById,
    required this.selectedType,
    required this.selectedSurah,
    required this.onSelectType,
    required this.onSelectSurah,
    required this.onSelectPage,
    required this.onDeleteObservation,
  });

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.accentGreen),
      );
    }

    final normalizedQuery = normalizeArabicForSearch(query);
    final filtered = observations.where((o) {
      if (selectedSurah != null && o.start.surah != selectedSurah) {
        return false;
      }
      if (selectedType != null && o.type != selectedType) {
        return false;
      }
      if (normalizedQuery.isEmpty) return true;
      final rawSearch =
          snippetsById[o.id]?.searchText ?? extractObservationSearchText(o);
      final search = normalizeArabicForSearch(rawSearch);
      final note = normalizeArabicForSearch(o.note ?? '');
      return search.contains(normalizedQuery) || note.contains(normalizedQuery);
    }).toList();

    final surahCounts = <int, int>{};
    for (final o in observations) {
      surahCounts[o.start.surah] = (surahCounts[o.start.surah] ?? 0) + 1;
    }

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
        const SizedBox(height: 8),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      observations.isEmpty
                          ? 'لا توجد مواضع محفوظة بعد.\nاضغط مطولاً واسحب على الكلمات لتسجيل خطأ أو ملاحظة.'
                          : 'لا توجد نتائج مطابقة للتصفية الحالية.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.mutedInk,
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

  const _ObservationListTile({
    required this.observation,
    required this.qcfSnippet,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final surahName = getSurahNameArabic(observation.start.surah);
    final verseLabel = convertToArabicNumber('${observation.start.verse}');
    final pageLabel = convertToArabicNumber('${observation.pageNumber}');

    return Material(
      color: AppColors.cardBg,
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
                            color: observation.type.markerColor,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            observation.type.labelAr,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '$surahName • آية $verseLabel',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink,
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
                          color: AppColors.ink,
                          height: 1.5,
                        ),
                      ),
                    ],
                    if (observation.note != null &&
                        observation.note!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.notes_rounded,
                            size: 14,
                            color: AppColors.accentGreen,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              observation.note!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.ink,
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
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.mutedInk,
                  fontWeight: FontWeight.w500,
                ),
              ),
              IconButton(
                icon: const Icon(
                  Icons.delete_outline,
                  size: 20,
                  color: AppColors.mutedInk,
                ),
                tooltip: 'حذف الموضع',
                onPressed: onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
