import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../../core/theme/app_colors.dart';
import '../../models/memorization_observation.dart';
import '../../utils/observation_text_helper.dart';

/// Displays the top recurring active observations (`repeatCount >= 2`) so users
/// can jump straight to their chronic weak spots.
class MostRepeatedSection extends StatelessWidget {
  final List<MemorizationObservation> observations;
  final ValueChanged<int> onJumpToPage;

  const MostRepeatedSection({
    super.key,
    required this.observations,
    required this.onJumpToPage,
  });

  @override
  Widget build(BuildContext context) {
    if (observations.isEmpty) return const SizedBox.shrink();
    final palette = AppColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'الأكثر تكراراً',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: palette.ink,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: palette.cardBg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              for (var i = 0; i < observations.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    indent: 14,
                    endIndent: 14,
                    color: palette.borderSubtle,
                  ),
                _MostRepeatedTile(
                  observation: observations[i],
                  onTap: () => onJumpToPage(observations[i].pageNumber),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _MostRepeatedTile extends StatelessWidget {
  final MemorizationObservation observation;
  final VoidCallback onTap;

  const _MostRepeatedTile({
    required this.observation,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final surahName = getSurahNameArabic(observation.start.surah);
    final verseLabel = convertToArabicNumber('${observation.start.verse}');
    final pageLabel = convertToArabicNumber('${observation.pageNumber}');
    final repeatLabel = convertToArabicNumber('${observation.repeatCount}');
    final snippet = extractObservationQcfSnippet(observation);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: observation.type.gradedMarkerColor(
                  observation.repeatCount,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '×$repeatLabel',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: observation.type.swatchColor,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$surahName • آية $verseLabel (${observation.type.labelAr})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                    ),
                  ),
                  if (snippet.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      snippet,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontFamily: qcfPageFont(observation.pageNumber),
                        package: 'qcf_quran',
                        fontSize: 18,
                        color: palette.ink,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'ص $pageLabel',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: palette.mutedInk,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_left_rounded,
              size: 18,
              color: palette.mutedInk,
            ),
          ],
        ),
      ),
    );
  }
}
