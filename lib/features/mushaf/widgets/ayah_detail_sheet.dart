import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/quran_metadata.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/sheet_handle.dart';
import '../../memorization/models/memorization_observation.dart';
import '../../memorization/utils/observation_text_helper.dart';
import '../../memorization/widgets/observation_action_sheet.dart';
import 'ayah_mutashabihat_tab.dart';
import 'ayah_tadabbur_tab.dart';

/// Shows a modal bottom sheet for the tapped ayah with 4 tabs:
/// observations in the ayah, Tafsir, Mutashabihat, and Tadabbur.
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

  const _AyahDetailContent({
    required this.pageNumber,
    required this.surah,
    required this.verse,
    required this.initialTabIndex,
    required this.observationsListenable,
    required this.onUpdateObservation,
    required this.onDeleteObservation,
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
            length: 4,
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
                      ),
                      const _ComingSoonTab(
                        icon: Icons.menu_book_outlined,
                        title: 'التفسير',
                      ),
                      AyahMutashabihatTab(surah: surah, verse: verse),
                      AyahTadabburTab(surah: surah, verse: verse),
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

  const _AyahObservationsTab({
    required this.surah,
    required this.verse,
    required this.observationsListenable,
    required this.onUpdateObservation,
    required this.onDeleteObservation,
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
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'لا توجد مواضع إحكام مسجلة في هذه الآية.\nاضغط مطولاً واسحب على الكلمات لتسجيل موضع.',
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

  const _AyahObservationCard({
    required this.observation,
    required this.onTap,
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
                      color: observation.type.markerColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      observation.type.labelAr,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: observation.type.swatchColor,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: palette.mutedInk,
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

class _ComingSoonTab extends StatelessWidget {
  final IconData icon;
  final String title;

  const _ComingSoonTab({
    required this.icon,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 36, color: palette.mutedInk),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: palette.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'قريباً',
            style: TextStyle(
              fontSize: 14,
              color: palette.mutedInk,
            ),
          ),
        ],
      ),
    );
  }
}
