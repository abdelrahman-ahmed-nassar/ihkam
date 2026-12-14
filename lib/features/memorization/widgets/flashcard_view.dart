import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/theme/app_colors.dart';
import '../models/memorization_observation.dart';
import '../utils/flashcard_text_helper.dart';

/// Displays either the prompt (front) or highlighted answer (back) for a
/// [MemorizationObservation] flashcard.
class FlashcardView extends StatelessWidget {
  final MemorizationObservation observation;
  final bool revealed;
  final VoidCallback onToggleReveal;
  final VoidCallback onOpenInMushaf;

  const FlashcardView({
    super.key,
    required this.observation,
    required this.revealed,
    required this.onToggleReveal,
    required this.onOpenInMushaf,
  });

  @override
  Widget build(BuildContext context) {
    final surahName = getSurahNameArabic(observation.start.surah);
    final verseLabel = convertToArabicNumber('${observation.start.verse}');

    return Material(
      color: AppColors.cardBg,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onToggleReveal,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: observation.type.markerColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      observation.type.labelAr,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '$surahName • آية $verseLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Text.rich(
                      TextSpan(
                        children: revealed
                            ? buildFlashcardAnswerSpans(observation)
                            : buildFlashcardPromptSpans(observation),
                      ),
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(color: AppColors.ink),
                    ),
                  ),
                ),
              ),
              if (revealed) ...[
                if (observation.note != null &&
                    observation.note!.isNotEmpty) ...[
                  const Divider(color: AppColors.borderSubtle, height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.notes_rounded,
                        size: 16,
                        color: AppColors.accentGreen,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          observation.note!,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.ink,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    onPressed: onOpenInMushaf,
                    icon: const Icon(
                      Icons.menu_book_outlined,
                      size: 18,
                      color: AppColors.accentGreen,
                    ),
                    label: Text(
                      'فتح صفحة ${convertToArabicNumber('${observation.pageNumber}')}',
                      style: const TextStyle(
                        color: AppColors.accentGreen,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ] else ...[
                const SizedBox(height: 8),
                const Text(
                  'اضغط على البطاقة لإظهار الإجابة',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: AppColors.mutedInk),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
