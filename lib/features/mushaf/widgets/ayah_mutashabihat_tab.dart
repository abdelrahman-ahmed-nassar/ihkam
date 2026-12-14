import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/qcf_text_helper.dart';
import '../../../core/theme/app_colors.dart';
import '../../memorization/models/observation_type.dart';
import '../data/mutashabihat_repository.dart';

/// Tab content displaying Mutashabihat phrases found in `(surah, verse)` and
/// the matching ayahs where each phrase appears.
class AyahMutashabihatTab extends StatefulWidget {
  final int surah;
  final int verse;
  final MutashabihatRepository? repository;

  const AyahMutashabihatTab({
    super.key,
    required this.surah,
    required this.verse,
    this.repository,
  });

  @override
  State<AyahMutashabihatTab> createState() => _AyahMutashabihatTabState();
}

class _AyahMutashabihatTabState extends State<AyahMutashabihatTab> {
  static const int _previewLimit = 3;

  late final MutashabihatRepository _repository;
  List<MutashabihatPhrase> _phrases = const [];
  final Set<String> _expandedPhraseIds = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? MutashabihatRepository.instance;
    _load();
  }

  Future<void> _load() async {
    final items = await _repository.getForAyah(widget.surah, widget.verse);
    if (!mounted) return;
    setState(() {
      _phrases = items;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    if (_loading) {
      return Center(
        child: CircularProgressIndicator(color: palette.accentGreen),
      );
    }

    if (_phrases.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'لا توجد متشابهات مسجلة لهذه الآية.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.mutedInk,
              fontSize: 14,
              height: 1.6,
            ),
          ),
        ),
      );
    }

    final highlightColor = ObservationType.mutashabihat.markerColor;
    final currentPage = getPageNumber(widget.surah, widget.verse);

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
      itemCount: _phrases.length,
      separatorBuilder: (_, _) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final phrase = _phrases[index];
        final ayahCountLabel = convertToArabicNumber('${phrase.ayahCount}');
        final surahCountLabel = convertToArabicNumber('${phrase.surahCount}');
        final isExpanded = _expandedPhraseIds.contains(phrase.id);
        final hasMore = phrase.matches.length > _previewLimit;
        final visibleMatches = (hasMore && !isExpanded)
            ? phrase.matches.take(_previewLimit).toList()
            : phrase.matches;
        final totalMatchesLabel =
            convertToArabicNumber('${phrase.matches.length}');

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: palette.paperBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    _ordinalMawdiLabel(index),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: palette.ink,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: highlightColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$ayahCountLabel آيات • $surahCountLabel سور',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: ObservationType.mutashabihat.swatchColor,
                      ),
                    ),
                  ),
                ],
              ),
              if (phrase.currentAyahRanges.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    children: buildHighlightedAyahSpans(
                      surah: widget.surah,
                      verse: widget.verse,
                      highlightRanges: phrase.currentAyahRanges,
                      highlightColor: highlightColor,
                      includeVerseEnd: false,
                    ),
                  ),
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: qcfPageFont(currentPage),
                    package: 'qcf_quran',
                    fontSize: 19,
                    color: palette.ink,
                    height: 1.5,
                  ),
                ),
              ],
              Divider(color: palette.borderSubtle, height: 18),
              for (final match in visibleMatches) ...[
                _MutashabihatMatchCard(
                  match: match,
                  highlightColor: highlightColor,
                  onTap: () => Navigator.of(context).pop((
                    pageNumber: getPageNumber(match.surah, match.verse),
                    surah: match.surah,
                    verse: match.verse,
                  )),
                ),
                const SizedBox(height: 8),
              ],
              if (hasMore)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: palette.accentGreen,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                    ),
                    icon: Icon(
                      isExpanded ? Icons.expand_less : Icons.expand_more,
                      size: 18,
                    ),
                    label: Text(
                      isExpanded
                          ? 'عرض أقل'
                          : 'عرض الكل ($totalMatchesLabel)',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: () => setState(() {
                      if (isExpanded) {
                        _expandedPhraseIds.remove(phrase.id);
                      } else {
                        _expandedPhraseIds.add(phrase.id);
                      }
                    }),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

String _ordinalMawdiLabel(int index) {
  const ordinals = [
    'الموضع الأول',
    'الموضع الثاني',
    'الموضع الثالث',
    'الموضع الرابع',
    'الموضع الخامس',
    'الموضع السادس',
    'الموضع السابع',
    'الموضع الثامن',
    'الموضع التاسع',
    'الموضع العاشر',
  ];
  if (index < ordinals.length) return ordinals[index];
  return 'الموضع ${convertToArabicNumber('${index + 1}')}';
}

class _MutashabihatMatchCard extends StatelessWidget {
  final MutashabihatMatch match;
  final Color highlightColor;
  final VoidCallback onTap;

  const _MutashabihatMatchCard({
    required this.match,
    required this.highlightColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final surahName = getSurahNameArabic(match.surah);
    final verseLabel = convertToArabicNumber('${match.verse}');
    final matchPage = getPageNumber(match.surah, match.verse);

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
                    '$surahName • آية $verseLabel',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: palette.accentGreen,
                    ),
                  ),
                  const Spacer(),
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
                    surah: match.surah,
                    verse: match.verse,
                    highlightRanges: match.ranges,
                    highlightColor: highlightColor,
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
            ],
          ),
        ),
      ),
    );
  }
}
