import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/qcf_text_helper.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/arabic_formatters.dart';

/// Card showing an ayah occurrence with highlighted QCF ranges, optional note,
/// and optional remove action (for personal Mutashabihat groups).
class MutashabihatMatchCard extends StatelessWidget {
  final int surah;
  final int verse;
  final int? endVerse;
  final List<WordIndexRange> ranges;
  final String? note;
  final bool mapWordRangesToGlyphs;
  final Color highlightColor;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  const MutashabihatMatchCard({
    super.key,
    required this.surah,
    required this.verse,
    this.endVerse,
    required this.ranges,
    this.note,
    this.mapWordRangesToGlyphs = true,
    required this.highlightColor,
    required this.onTap,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final matchPage = getPageNumber(surah, verse);

    return Material(
      color: palette.cardBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    ArabicFormatters.surahAyahLabel(
                      surah,
                      verse,
                      endVerse: endVerse,
                    ),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: palette.accentGreen,
                    ),
                  ),
                  const Spacer(),
                  if (onRemove != null) ...[
                    IconButton(
                      icon: Icon(
                        Icons.remove_circle_outline,
                        size: 18,
                        color: palette.danger,
                      ),
                      tooltip: 'إزالة من المجموعة',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: onRemove,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Icon(
                    Icons.chevron_left,
                    size: 18,
                    color: palette.mutedInk,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text.rich(
                TextSpan(
                  children: buildHighlightedAyahSpans(
                    surah: surah,
                    verse: verse,
                    highlightRanges: ranges,
                    highlightColor: highlightColor,
                    mapWordRangesToGlyphs: mapWordRangesToGlyphs,
                  ),
                ),
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: qcfPageFont(matchPage),
                  package: 'qcf_quran',
                  fontSize: 20,
                  color: palette.ink,
                  height: 1.5,
                ),
              ),
              if (note != null && note!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  note!,
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.mutedInk,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
