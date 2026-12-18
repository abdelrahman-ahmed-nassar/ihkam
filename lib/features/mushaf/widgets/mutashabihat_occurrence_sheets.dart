import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/qcf_text_helper.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/arabic_formatters.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../memorization/data/observation_repository.dart';
import '../../memorization/models/memorization_observation.dart';
import '../models/mutashabihat_list_items.dart';
import '../models/mutashabihat_models.dart';
import 'mutashabihat_match_card.dart';

class PhraseOccurrencesSheet extends StatelessWidget {
  final MutashabihatGlobalPhrase phrase;

  const PhraseOccurrencesSheet({super.key, required this.phrase});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final highlightColor = ObservationType.mutashabihat.markerColor;
    final ayahCountLabel = convertToArabicNumber('${phrase.ayahCount}');
    final surahCountLabel = convertToArabicNumber('${phrase.surahCount}');
    final sourcePage = getPageNumber(phrase.sourceSurah, phrase.sourceVerse);
    final phraseQcf = extractPhraseQcf(phrase);

    return _OccurrencesSheetShell(
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$ayahCountLabel آيات • $surahCountLabel سور',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: ObservationType.mutashabihat.swatchColor,
            ),
          ),
          if (phraseQcf.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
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
          ],
        ],
      ),
      itemCount: phrase.matches.length,
      itemBuilder: (context, index) {
        final match = phrase.matches[index];
        return MutashabihatMatchCard(
          surah: match.surah,
          verse: match.verse,
          ranges: match.ranges,
          highlightColor: highlightColor,
          onTap: () => _popTarget(context, match.surah, match.verse),
        );
      },
    );
  }
}

class SimilarAyahOccurrencesSheet extends StatelessWidget {
  final SimilarAyahGlobalGroup group;

  const SimilarAyahOccurrencesSheet({super.key, required this.group});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final highlightColor = ObservationType.mutashabihat.markerColor;
    final sourcePage = getPageNumber(group.surah, group.verse);
    final matchCountLabel = convertToArabicNumber('${group.matches.length}');
    final label = ArabicFormatters.surahAyahLabel(group.surah, group.verse);

    return _OccurrencesSheetShell(
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$label ($matchCountLabel آيات قريبة)',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: ObservationType.mutashabihat.swatchColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            getVerseQCF(group.surah, group.verse),
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: qcfPageFont(sourcePage),
              package: 'qcf_quran',
              fontSize: 20,
              color: palette.ink,
              height: 1.5,
            ),
          ),
        ],
      ),
      itemCount: group.matches.length,
      itemBuilder: (context, index) {
        final match = group.matches[index];
        return MutashabihatMatchCard(
          surah: match.surah,
          verse: match.verse,
          endVerse: match.endVerse,
          ranges: match.matchedRanges,
          highlightColor: highlightColor,
          onTap: () => _popTarget(context, match.surah, match.verse),
        );
      },
    );
  }
}

class PersonalMutashabihatOccurrencesSheet extends StatefulWidget {
  final PersonalMutashabihatEntry item;
  final ObservationRepository repository;

  const PersonalMutashabihatOccurrencesSheet({
    super.key,
    required this.item,
    required this.repository,
  });

  @override
  State<PersonalMutashabihatOccurrencesSheet> createState() =>
      _PersonalMutashabihatOccurrencesSheetState();
}

class _PersonalMutashabihatOccurrencesSheetState
    extends State<PersonalMutashabihatOccurrencesSheet> {
  late String _name;
  late List<MemorizationObservation> _observations;

  @override
  void initState() {
    super.initState();
    _name = widget.item.group.name;
    _observations = List<MemorizationObservation>.of(
      widget.item.group.observations,
    );
  }

  Future<void> _renameGroup() async {
    final controller = TextEditingController(text: _name);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تعديل اسم المجموعة'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'اسم المجموعة'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (updated == null || updated.isEmpty) return;
    await widget.repository.renameMutashabihatGroup(
      widget.item.group.id,
      updated,
    );
    if (mounted) setState(() => _name = updated);
  }

  Future<void> _deleteGroup() async {
    await widget.repository.deleteMutashabihatGroup(widget.item.group.id);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _removeObservation(MemorizationObservation obs) async {
    final obsId = obs.id;
    if (obsId == null) return;
    await widget.repository.removeObservationFromGroup(
      widget.item.group.id,
      obsId,
    );
    if (!mounted) return;
    setState(() {
      _observations.removeWhere((o) => o.id == obsId);
    });
    if (_observations.isEmpty) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final highlightColor = ObservationType.mutashabihat.markerColor;
    final countLabel = convertToArabicNumber('${_observations.length}');
    final surahIds = {for (final o in _observations) o.start.surah};
    final surahCountLabel = convertToArabicNumber('${surahIds.length}');

    return _OccurrencesSheetShell(
      headerTopSpacing: 8,
      headerBottomSpacing: 8,
      header: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _name,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$countLabel مواضع • $surahCountLabel سور',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: ObservationType.mutashabihat.swatchColor,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.edit_outlined,
              size: 20,
              color: palette.mutedInk,
            ),
            tooltip: 'تعديل اسم المجموعة',
            onPressed: _renameGroup,
          ),
          IconButton(
            icon: Icon(
              Icons.delete_outline,
              size: 20,
              color: palette.danger,
            ),
            tooltip: 'حذف المجموعة',
            onPressed: _deleteGroup,
          ),
        ],
      ),
      itemCount: _observations.length,
      itemBuilder: (context, index) {
        final obs = _observations[index];
        final ranges = obs.start.surah == obs.end.surah &&
                obs.start.verse == obs.end.verse
            ? [WordIndexRange(obs.start.wordIndex, obs.end.wordIndex)]
            : const <WordIndexRange>[];
        return MutashabihatMatchCard(
          surah: obs.start.surah,
          verse: obs.start.verse,
          endVerse: obs.end.verse != obs.start.verse ? obs.end.verse : null,
          ranges: ranges,
          note: obs.note,
          mapWordRangesToGlyphs: false,
          highlightColor: highlightColor,
          onTap: () => _popTarget(context, obs.start.surah, obs.start.verse),
          onRemove: () => _removeObservation(obs),
        );
      },
    );
  }
}

void _popTarget(BuildContext context, int surah, int verse) {
  Navigator.of(context).pop((
    pageNumber: getPageNumber(surah, verse),
    surah: surah,
    verse: verse,
  ));
}

class _OccurrencesSheetShell extends StatelessWidget {
  final Widget header;
  final double headerTopSpacing;
  final double headerBottomSpacing;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  const _OccurrencesSheetShell({
    required this.header,
    this.headerTopSpacing = 12,
    this.headerBottomSpacing = 10,
    required this.itemCount,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return AppSheetShell(
      heightFactor: 0.7,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: headerTopSpacing),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: header,
          ),
          SizedBox(height: headerBottomSpacing),
          Divider(color: palette.borderSubtle, height: 1),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              itemCount: itemCount,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: itemBuilder,
            ),
          ),
        ],
      ),
    );
  }
}
