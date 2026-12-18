import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/qcf_text_helper.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/arabic_formatters.dart';
import '../../memorization/models/memorization_observation.dart';
import '../models/mutashabihat_list_items.dart';
import '../models/mutashabihat_models.dart';

class MutashabihatPhraseCard extends StatelessWidget {
  final MutashabihatGlobalPhrase phrase;
  final VoidCallback onTap;

  const MutashabihatPhraseCard({
    super.key,
    required this.phrase,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final sourcePage = getPageNumber(phrase.sourceSurah, phrase.sourceVerse);
    final ayahCountLabel = convertToArabicNumber('${phrase.ayahCount}');
    final surahCountLabel = convertToArabicNumber('${phrase.surahCount}');
    final phraseQcf = extractPhraseQcf(phrase);

    return _MutashabihatCardShell(
      onTap: onTap,
      header: Row(
        children: [
          _MutashabihatCountBadge('$ayahCountLabel آيات • $surahCountLabel سور'),
          const Spacer(),
          Icon(Icons.chevron_left, size: 18, color: palette.mutedInk),
        ],
      ),
      body: phraseQcf.isNotEmpty
          ? Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                phraseQcf,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: qcfPageFont(sourcePage),
                  package: 'qcf_quran',
                  fontSize: 21,
                  color: palette.ink,
                  height: 1.5,
                ),
              ),
            )
          : null,
    );
  }
}

class SimilarAyahGroupCard extends StatelessWidget {
  final SimilarAyahGlobalGroup group;
  final VoidCallback onTap;

  const SimilarAyahGroupCard({
    super.key,
    required this.group,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final sourcePage = getPageNumber(group.surah, group.verse);
    final matchCountLabel = convertToArabicNumber('${group.matches.length}');

    return _MutashabihatCardShell(
      onTap: onTap,
      header: Row(
        children: [
          _MutashabihatCountBadge('$matchCountLabel آيات قريبة'),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              ArabicFormatters.surahAyahLabel(group.surah, group.verse),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: palette.accentGreen,
              ),
            ),
          ),
          Icon(Icons.chevron_left, size: 18, color: palette.mutedInk),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          getVerseQCF(group.surah, group.verse),
          textDirection: TextDirection.rtl,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: qcfPageFont(sourcePage),
            package: 'qcf_quran',
            fontSize: 20,
            color: palette.ink,
            height: 1.5,
          ),
        ),
      ),
    );
  }
}

class PersonalMutashabihatCard extends StatelessWidget {
  final PersonalMutashabihatEntry item;
  final VoidCallback onTap;

  const PersonalMutashabihatCard({
    super.key,
    required this.item,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final highlightColor = ObservationType.mutashabihat.markerColor;
    final observations = item.group.observations;
    final first = observations.first;
    final firstPage = getPageNumber(first.start.surah, first.start.verse);
    final countLabel = convertToArabicNumber('${observations.length}');
    final surahCountLabel = convertToArabicNumber('${item.surahIds.length}');
    final firstRanges = first.start.surah == first.end.surah &&
            first.start.verse == first.end.verse
        ? [WordIndexRange(first.start.wordIndex, first.end.wordIndex)]
        : const <WordIndexRange>[];

    return _MutashabihatCardShell(
      onTap: onTap,
      header: Row(
        children: [
          _MutashabihatCountBadge('$countLabel مواضع • $surahCountLabel سور'),
          const Spacer(),
          Icon(Icons.chevron_left, size: 18, color: palette.mutedInk),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 6),
          Text(
            item.group.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: palette.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text.rich(
            TextSpan(
              children: buildHighlightedAyahSpans(
                surah: first.start.surah,
                verse: first.start.verse,
                highlightRanges: firstRanges,
                highlightColor: highlightColor,
                mapWordRangesToGlyphs: false,
              ),
            ),
            textDirection: TextDirection.rtl,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: qcfPageFont(firstPage),
              package: 'qcf_quran',
              fontSize: 20,
              color: palette.ink,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class UngroupedPersonalCard extends StatelessWidget {
  final MemorizationObservation observation;
  final VoidCallback onTap;
  final VoidCallback onAddToGroup;

  const UngroupedPersonalCard({
    super.key,
    required this.observation,
    required this.onTap,
    required this.onAddToGroup,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final highlightColor = ObservationType.mutashabihat.markerColor;
    final page = getPageNumber(observation.start.surah, observation.start.verse);
    final ranges = observation.start.surah == observation.end.surah &&
            observation.start.verse == observation.end.verse
        ? [WordIndexRange(observation.start.wordIndex, observation.end.wordIndex)]
        : const <WordIndexRange>[];

    return _MutashabihatCardShell(
      onTap: onTap,
      header: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: palette.paperBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: palette.borderSubtle),
            ),
            child: Text(
              'بدون مجموعة',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: palette.mutedInk,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              ArabicFormatters.surahAyahLabel(
                observation.start.surah,
                observation.start.verse,
              ),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: palette.accentGreen,
              ),
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.playlist_add,
              size: 20,
              color: ObservationType.mutashabihat.swatchColor,
            ),
            tooltip: 'إضافة إلى مجموعة',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            visualDensity: VisualDensity.compact,
            onPressed: onAddToGroup,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              children: buildHighlightedAyahSpans(
                surah: observation.start.surah,
                verse: observation.start.verse,
                highlightRanges: ranges,
                highlightColor: highlightColor,
                mapWordRangesToGlyphs: false,
              ),
            ),
            textDirection: TextDirection.rtl,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: qcfPageFont(page),
              package: 'qcf_quran',
              fontSize: 20,
              color: palette.ink,
              height: 1.5,
            ),
          ),
          if (observation.note != null && observation.note!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              observation.note!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: palette.mutedInk,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MutashabihatCardShell extends StatelessWidget {
  final Widget header;
  final Widget? body;
  final VoidCallback onTap;

  const _MutashabihatCardShell({
    required this.header,
    this.body,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Material(
      color: palette.cardBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              ?body,
            ],
          ),
        ),
      ),
    );
  }
}

class _MutashabihatCountBadge extends StatelessWidget {
  final String label;

  const _MutashabihatCountBadge(this.label);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: ObservationType.mutashabihat.markerColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: ObservationType.mutashabihat.swatchColor,
        ),
      ),
    );
  }
}
