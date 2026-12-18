import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/arabic_formatters.dart';
import '../models/review_session.dart';
import '../utils/observation_text_helper.dart';

/// Displays a [SessionObservationEntry] inside either a standalone card
/// ([wrappedInCard]: true) or a grouped list container ([wrappedInCard]: false).
class SessionObservationCard extends StatelessWidget {
  final SessionObservationEntry entry;
  final VoidCallback? onTap;
  final bool wrappedInCard;
  final bool showChevron;

  const SessionObservationCard({
    super.key,
    required this.entry,
    this.onTap,
    this.wrappedInCard = true,
    this.showChevron = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final obs = entry.observation;
    final snippet = extractObservationQcfSnippet(obs);
    final note = obs.note?.trim();
    final radius = BorderRadius.circular(wrappedInCard ? 12 : 14);

    final content = InkWell(
      borderRadius: radius,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: obs.type.markerColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${obs.type.labelAr} • ${entry.action.labelAr}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: obs.type.swatchColor,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  ArabicFormatters.surahAyahLabel(
                    obs.start.surah,
                    obs.start.verse,
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: palette.mutedInk,
                  ),
                ),
                if (showChevron) ...[
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_left_rounded,
                    size: 18,
                    color: palette.mutedInk,
                  ),
                ],
              ],
            ),
            if (snippet.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                snippet,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: qcfPageFont(obs.pageNumber),
                  package: 'qcf_quran',
                  fontSize: 20,
                  color: palette.ink,
                  height: 1.5,
                ),
              ),
            ],
            if (note != null && note.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                note,
                style: TextStyle(
                  fontSize: 12.5,
                  color: palette.mutedInk,
                  height: 1.4,
                ),
              ),
            ],
          ],
        ),
      ),
    );

    if (!wrappedInCard) return content;

    return Material(
      color: palette.cardBg,
      borderRadius: radius,
      child: content,
    );
  }
}
