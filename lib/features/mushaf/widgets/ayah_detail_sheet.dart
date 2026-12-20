import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/quran_metadata.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_controller.dart';
import '../../../core/widgets/sheet_handle.dart';
import '../models/word_selection_mode.dart';
import '../../memorization/models/memorization_observation.dart';
import '../../memorization/utils/observation_text_helper.dart';
import '../../memorization/widgets/observation_action_sheet.dart';
import 'ayah_gharib_tab.dart';
import 'ayah_mutashabihat_tab.dart';
import 'ayah_tadabbur_tab.dart';
import 'ayah_tafsir_tab.dart';

/// Shows a modal bottom sheet for the tapped ayah with 5 tabs:
/// observations in the ayah, Tafsir, Mutashabihat, Tadabbur, and Gharib al-Quran.
/// Returns a target `(pageNumber, surah, verse)` if the user selects a similar
/// ayah in the Mutashabihat tab.
Future<({int pageNumber, int surah, int verse})?> showAyahDetailSheet({
  required BuildContext context,
  required int pageNumber,
  required int surah,
  required int verse,
  int initialTabIndex = 0,
  required ValueListenable<List<MemorizationObservation>> observationsListenable,
  required Future<void> Function(
    MemorizationObservation observation,
    ObservationType type,
    String? note,
  ) onUpdateObservation,
  required Future<void> Function(MemorizationObservation observation)
      onDeleteObservation,
  Future<void> Function(MemorizationObservation observation)?
      onIncrementRepeat,
  Future<void> Function(MemorizationObservation observation, bool isMastered)?
      onSetMastered,
}) {
  return showModalBottomSheet<({int pageNumber, int surah, int verse})>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.of(context).paperBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _AyahDetailContent(
      pageNumber: pageNumber,
      surah: surah,
      verse: verse,
      initialTabIndex: initialTabIndex,
      observationsListenable: observationsListenable,
      onUpdateObservation: onUpdateObservation,
      onDeleteObservation: onDeleteObservation,
      onIncrementRepeat: onIncrementRepeat,
      onSetMastered: onSetMastered,
    ),
  );
}

class _AyahDetailContent extends StatelessWidget {
  final int pageNumber;
  final int surah;
  final int verse;
  final int initialTabIndex;
  final ValueListenable<List<MemorizationObservation>> observationsListenable;
  final Future<void> Function(
    MemorizationObservation observation,
    ObservationType type,
    String? note,
  ) onUpdateObservation;
  final Future<void> Function(MemorizationObservation observation)
      onDeleteObservation;
  final Future<void> Function(MemorizationObservation observation)?
      onIncrementRepeat;
  final Future<void> Function(
    MemorizationObservation observation,
    bool isMastered,
  )? onSetMastered;

  const _AyahDetailContent({
    required this.pageNumber,
    required this.surah,
    required this.verse,
    required this.initialTabIndex,
    required this.observationsListenable,
    required this.onUpdateObservation,
    required this.onDeleteObservation,
    this.onIncrementRepeat,
    this.onSetMastered,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final surahName = getSurahNameArabic(surah);
    final verseLabel = convertToArabicNumber('$verse');
    final ayahQcf =
        getVerseQCF(surah, verse, verseEndSymbol: true).replaceAll('\n', '');
    final screenHeight = MediaQuery.sizeOf(context).height;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxAvailable = screenHeight - bottomInset - 48;
    final sheetHeight = (screenHeight * 0.65).clamp(
      240.0,
      maxAvailable > 240.0 ? maxAvailable : 240.0,
    );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: SizedBox(
            height: sheetHeight,
          child: DefaultTabController(
            length: 5,
            initialIndex: initialTabIndex,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                const SheetHandle(),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '$surahName • آية $verseLabel',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: palette.ink,
                        ),
                      ),
                      if (ayahQcf.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          ayahQcf,
                          maxLines: 2,
                          overflow: TextOverflow.fade,
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                            fontFamily: qcfPageFont(pageNumber),
                            package: 'qcf_quran',
                            fontSize: 20,
                            color: palette.ink,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.center,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 12),
                  labelColor: palette.accentGreen,
                  unselectedLabelColor: palette.mutedInk,
                  indicatorColor: palette.accentGreen,
                  dividerColor: palette.borderSubtle,
                  labelStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                  tabs: const [
                    Tab(text: 'مواضع الإحكام'),
                    Tab(text: 'التفسير'),
                    Tab(text: 'المتشابهات'),
                    Tab(text: 'التدبر'),
                    Tab(text: 'غريب القرآن'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _AyahObservationsTab(
                        surah: surah,
                        verse: verse,
                        observationsListenable: observationsListenable,
                        onUpdateObservation: onUpdateObservation,
                        onDeleteObservation: onDeleteObservation,
                        onIncrementRepeat: onIncrementRepeat,
                        onSetMastered: onSetMastered,
                      ),
                      AyahTafsirTab(surah: surah, verse: verse),
                      AyahMutashabihatTab(surah: surah, verse: verse),
                      AyahTadabburTab(surah: surah, verse: verse),
                      AyahGharibTab(surah: surah, verse: verse),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }
}

class _AyahObservationsTab extends StatelessWidget {
  final int surah;
  final int verse;
  final ValueListenable<List<MemorizationObservation>> observationsListenable;
  final Future<void> Function(
    MemorizationObservation observation,
    ObservationType type,
    String? note,
  ) onUpdateObservation;
  final Future<void> Function(MemorizationObservation observation)
      onDeleteObservation;
  final Future<void> Function(MemorizationObservation observation)?
      onIncrementRepeat;
  final Future<void> Function(
    MemorizationObservation observation,
    bool isMastered,
  )? onSetMastered;

  const _AyahObservationsTab({
    required this.surah,
    required this.verse,
    required this.observationsListenable,
    required this.onUpdateObservation,
    required this.onDeleteObservation,
    this.onIncrementRepeat,
    this.onSetMastered,
  });

  @override
  Widget build(BuildContext context) {
    final ayahId = globalAyahId(surah, verse);

    return ValueListenableBuilder<List<MemorizationObservation>>(
      valueListenable: observationsListenable,
      builder: (context, allObservations, _) {
        final ayahObservations = allObservations
            .where(
              (obs) =>
                  obs.startGlobalAyah <= ayahId && obs.endGlobalAyah >= ayahId,
            )
            .toList();

        if (ayahObservations.isEmpty) {
          final isLongPress =
              AppThemeController.maybeOf(context)?.wordSelectionMode ==
                  WordSelectionMode.longPress;
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                isLongPress
                    ? 'لا توجد مواضع إحكام مسجلة في هذه الآية.\nاضغط مطولاً واسحب على الكلمات لتسجيل موضع.'
                    : 'لا توجد مواضع إحكام مسجلة في هذه الآية.\nاضغط على أي كلمة في المصحف لتحديدها وتسجيل موضع.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.of(context).mutedInk,
                  fontSize: 14,
                  height: 1.6,
                ),
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          itemCount: ayahObservations.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final obs = ayahObservations[index];
            return _AyahObservationCard(
              observation: obs,
              onTap: () => showObservationActionSheet(
                context: context,
                observation: obs,
                onUpdate: (type, note) => onUpdateObservation(obs, type, note),
                onDelete: () => onDeleteObservation(obs),
              ),
              onDelete: () => onDeleteObservation(obs),
              onIncrementRepeat: onIncrementRepeat != null
                  ? () => onIncrementRepeat!(obs)
                  : null,
              onToggleMastered: onSetMastered != null
                  ? () => onSetMastered!(obs, !obs.isMastered)
                  : null,
            );
          },
        );
      },
    );
  }
}

class _AyahObservationCard extends StatelessWidget {
  final MemorizationObservation observation;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback? onIncrementRepeat;
  final VoidCallback? onToggleMastered;

  const _AyahObservationCard({
    required this.observation,
    required this.onTap,
    required this.onDelete,
    this.onIncrementRepeat,
    this.onToggleMastered,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final snippet = extractObservationQcfSnippet(observation);
    final note = observation.note?.trim();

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
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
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
                        color: observation.type.swatchColor,
                      ),
                    ),
                  ),
                  if (observation.isMastered) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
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
                  const Spacer(),
                  if (onIncrementRepeat != null) ...[
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: onIncrementRepeat,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(color: palette.borderSubtle),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '+١',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: palette.ink,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  if (onToggleMastered != null) ...[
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
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: onToggleMastered,
                    ),
                    const SizedBox(width: 2),
                  ],
                  Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: palette.mutedInk,
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: Icon(
                      Icons.delete_outline,
                      size: 18,
                      color: palette.danger,
                    ),
                    tooltip: 'حذف الموضع',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: onDelete,
                  ),
                ],
              ),
              if (snippet.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  snippet,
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
              if (note != null && note.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  note,
                  style: TextStyle(
                    fontSize: 13,
                    color: palette.mutedInk,
                    height: 1.4,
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
