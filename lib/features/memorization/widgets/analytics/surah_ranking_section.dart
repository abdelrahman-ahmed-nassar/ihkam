import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/analytics_repository.dart';
import '../../models/analytics_summary.dart';
import '../../models/memorization_observation.dart';
import '../../utils/observation_text_helper.dart';
import 'type_stacked_bar.dart';

enum SurahSortMode { byCount, byDensity }

class SurahRankingSection extends StatefulWidget {
  final List<SurahStat> surahs;
  final ObservationType? filterType;
  final ValueChanged<int> onJumpToPage;

  const SurahRankingSection({
    super.key,
    required this.surahs,
    required this.filterType,
    required this.onJumpToPage,
  });

  @override
  State<SurahRankingSection> createState() => _SurahRankingSectionState();
}

class _SurahRankingSectionState extends State<SurahRankingSection> {
  SurahSortMode _sortMode = SurahSortMode.byCount;

  List<SurahStat> _sorted() {
    final list = List<SurahStat>.from(widget.surahs);
    if (_sortMode == SurahSortMode.byDensity) {
      list.sort((a, b) => b.density.compareTo(a.density));
    } else {
      list.sort((a, b) => b.totalCount.compareTo(a.totalCount));
    }
    return list;
  }

  Future<void> _openSurahObservations(int surahId) async {
    final items = await AnalyticsRepository.instance.getObservationsForSurah(
      surahId,
      filterType: widget.filterType,
    );
    final snippets = [
      for (final obs in items) extractObservationQcfSnippet(obs),
    ];
    if (!mounted) return;

    final selectedPage = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.paperBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          maxChildSize: 0.9,
          builder: (_, controller) => Column(
            children: [
              const SizedBox(height: 12),
              Text(
                getSurahNameArabic(surahId),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.separated(
                  controller: controller,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, index) {
                    final obs = items[index];
                    final snippet = snippets[index];
                    return Material(
                      color: AppColors.cardBg,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => Navigator.of(ctx).pop(obs.pageNumber),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${obs.type.labelAr} • آية ${convertToArabicNumber('${obs.start.verse}')}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                    if (snippet.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        snippet,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        textDirection: TextDirection.rtl,
                                        style: TextStyle(
                                          fontFamily:
                                              qcfPageFont(obs.pageNumber),
                                          package: 'qcf_quran',
                                          fontSize: 19,
                                          color: AppColors.ink,
                                          height: 1.5,
                                        ),
                                      ),
                                    ],
                                    if (obs.note != null &&
                                        obs.note!.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        obs.note!,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.mutedInk,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Text(
                                convertToArabicNumber('${obs.pageNumber}'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.mutedInk,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (selectedPage != null) {
      widget.onJumpToPage(selectedPage);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.surahs.isEmpty) return const SizedBox.shrink();
    final sorted = _sorted();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Text(
              'ترتيب السور',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const Spacer(),
            SegmentedButton<SurahSortMode>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                selectedBackgroundColor: AppColors.accentGreen,
                selectedForegroundColor: Colors.white,
                foregroundColor: AppColors.ink,
                textStyle: const TextStyle(fontSize: 12),
              ),
              segments: const [
                ButtonSegment(
                  value: SurahSortMode.byCount,
                  label: Text('العدد'),
                ),
                ButtonSegment(
                  value: SurahSortMode.byDensity,
                  label: Text('الكثافة'),
                ),
              ],
              selected: {_sortMode},
              onSelectionChanged: (v) => setState(() => _sortMode = v.first),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...List.generate(sorted.length, (i) {
          final s = sorted[i];
          final metricLabel = _sortMode == SurahSortMode.byDensity
              ? '${(s.density * 100).toStringAsFixed(0)}٪'
              : convertToArabicNumber('${s.totalCount}');
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: AppColors.cardBg,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _openSurahObservations(s.surahId),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(
                            '${convertToArabicNumber('${i + 1}')}. ${getSurahNameArabic(s.surahId)}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            metricLabel,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.accentGreen,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      TypeStackedBar(byType: s.byType, height: 6),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}
