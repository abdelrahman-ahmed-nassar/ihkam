import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/qcf_text_helper.dart';
import '../../../core/quran/quran_metadata.dart';
import '../../../core/theme/app_colors.dart';
import '../../memorization/data/observation_repository.dart';
import '../../memorization/models/memorization_observation.dart';
import '../data/mutashabihat_repository.dart';

/// Tab content displaying Mutashabihat phrases found in `(surah, verse)`,
/// near-similar ayahs, and any user-linked personal Mutashabihat.
class AyahMutashabihatTab extends StatefulWidget {
  final int surah;
  final int verse;
  final MutashabihatRepository? repository;
  final ObservationRepository? observationRepository;

  const AyahMutashabihatTab({
    super.key,
    required this.surah,
    required this.verse,
    this.repository,
    this.observationRepository,
  });

  @override
  State<AyahMutashabihatTab> createState() => _AyahMutashabihatTabState();
}

class _AyahMutashabihatTabState extends State<AyahMutashabihatTab> {
  static const int _previewLimit = 3;

  late final MutashabihatRepository _repository;
  late final ObservationRepository _obsRepository;
  List<MutashabihatPhrase> _phrases = const [];
  List<SimilarAyahMatch> _similarAyahs = const [];
  List<PersonalMutashabihatGroup> _personalGroups = const [];
  final Set<String> _expandedPhraseIds = {};
  bool _similarExpanded = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? MutashabihatRepository.instance;
    _obsRepository = widget.observationRepository ?? ObservationRepository.instance;
    ObservationRepository.mutashabihatLinksVersion.addListener(_onLinksChanged);
    _load();
  }

  @override
  void dispose() {
    ObservationRepository.mutashabihatLinksVersion
        .removeListener(_onLinksChanged);
    super.dispose();
  }

  void _onLinksChanged() {
    if (mounted) _loadPersonalLinks();
  }

  Future<void> _loadPersonalLinks() async {
    final personal = await _fetchPersonalGroups();
    if (!mounted) return;
    setState(() => _personalGroups = personal);
  }

  Future<List<PersonalMutashabihatGroup>> _fetchPersonalGroups() async {
    try {
      return await _obsRepository.getMutashabihatGroupsForAyah(
        widget.surah,
        widget.verse,
      );
    } catch (_) {
      return const [];
    }
  }

  Future<void> _load() async {
    final phrasesFuture = _repository.getForAyah(widget.surah, widget.verse);
    final similarFuture =
        _repository.getSimilarAyahs(widget.surah, widget.verse);
    final personalFuture = _fetchPersonalGroups();
    final phrases = await phrasesFuture;
    final similar = await similarFuture;
    final personal = await personalFuture;
    if (!mounted) return;
    setState(() {
      _phrases = phrases;
      _similarAyahs = similar;
      _personalGroups = personal;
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

    if (_phrases.isEmpty && _similarAyahs.isEmpty && _personalGroups.isEmpty) {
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
    final personalOffset = _personalGroups.length;
    final hasSimilar = _similarAyahs.isNotEmpty;
    final totalSections =
        personalOffset + _phrases.length + (hasSimilar ? 1 : 0);

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
      itemCount: totalSections,
      separatorBuilder: (_, _) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        if (index < personalOffset) {
          return _buildPersonalGroupSection(
            context,
            palette,
            highlightColor,
            _personalGroups[index],
          );
        }
        final phraseIndex = index - personalOffset;
        if (phraseIndex == _phrases.length) {
          return _buildSimilarAyahsSection(context, palette, highlightColor);
        }
        final phrase = _phrases[phraseIndex];
        final ayahCountLabel = convertToArabicNumber('${phrase.ayahCount}');
        final surahCountLabel = convertToArabicNumber('${phrase.surahCount}');
        final isExpanded = _expandedPhraseIds.contains(phrase.id);
        final hasMore = phrase.matches.length > _previewLimit;
        final visibleMatches = (hasMore && !isExpanded)
            ? phrase.matches.take(_previewLimit).toList()
            : phrase.matches;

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
                    _ordinalMawdiLabel(phraseIndex),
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
                  surah: match.surah,
                  verse: match.verse,
                  ranges: match.ranges,
                  highlightColor: highlightColor,
                  onTap: () => _jumpToAyah(context, match.surah, match.verse),
                ),
                const SizedBox(height: 8),
              ],
              if (hasMore)
                _ExpandMatchesButton(
                  expanded: isExpanded,
                  totalCount: phrase.matches.length,
                  onPressed: () => setState(() {
                    if (isExpanded) {
                      _expandedPhraseIds.remove(phrase.id);
                    } else {
                      _expandedPhraseIds.add(phrase.id);
                    }
                  }),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPersonalGroupSection(
    BuildContext context,
    AppPalette palette,
    Color highlightColor,
    PersonalMutashabihatGroup group,
  ) {
    final ayahId = globalAyahId(widget.surah, widget.verse);
    final otherMatches = group.observations
        .where((o) => o.startGlobalAyah > ayahId || o.endGlobalAyah < ayahId)
        .toList();
    final countLabel = convertToArabicNumber('${group.observations.length}');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.paperBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: ObservationType.mutashabihat.swatchColor.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  group.name,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: ObservationType.mutashabihat.swatchColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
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
                  '$countLabel مواضع',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: ObservationType.mutashabihat.swatchColor,
                  ),
                ),
              ),
            ],
          ),
          Divider(color: palette.borderSubtle, height: 18),
          if (otherMatches.isEmpty)
            Text(
              'لا توجد مواضع أخرى في هذه المجموعة بعد.',
              style: TextStyle(fontSize: 13, color: palette.mutedInk),
            )
          else
            for (final obs in otherMatches) ...[
              _MutashabihatMatchCard(
                surah: obs.start.surah,
                verse: obs.start.verse,
                endVerse: obs.end.verse != obs.start.verse ? obs.end.verse : null,
                ranges: obs.start.surah == obs.end.surah &&
                        obs.start.verse == obs.end.verse
                    ? [WordIndexRange(obs.start.wordIndex, obs.end.wordIndex)]
                    : const [],
                note: obs.note,
                mapWordRangesToGlyphs: false,
                highlightColor: highlightColor,
                onTap: () =>
                    _jumpToAyah(context, obs.start.surah, obs.start.verse),
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }

  Widget _buildSimilarAyahsSection(
    BuildContext context,
    AppPalette palette,
    Color highlightColor,
  ) {
    final hasMore = _similarAyahs.length > _previewLimit;
    final visible = (hasMore && !_similarExpanded)
        ? _similarAyahs.take(_previewLimit).toList()
        : _similarAyahs;
    final countLabel = convertToArabicNumber('${_similarAyahs.length}');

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
                'آيات قريبة ومواضع التباس',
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
                  '$countLabel آيات',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: ObservationType.mutashabihat.swatchColor,
                  ),
                ),
              ),
            ],
          ),
          Divider(color: palette.borderSubtle, height: 18),
          for (final match in visible) ...[
            _MutashabihatMatchCard(
              surah: match.surah,
              verse: match.verse,
              endVerse: match.endVerse,
              ranges: match.matchedRanges,
              highlightColor: highlightColor,
              onTap: () => _jumpToAyah(context, match.surah, match.verse),
            ),
            const SizedBox(height: 8),
          ],
          if (hasMore)
            _ExpandMatchesButton(
              expanded: _similarExpanded,
              totalCount: _similarAyahs.length,
              onPressed: () =>
                  setState(() => _similarExpanded = !_similarExpanded),
            ),
        ],
      ),
    );
  }

  void _jumpToAyah(BuildContext context, int surah, int verse) {
    Navigator.of(context).pop((
      pageNumber: getPageNumber(surah, verse),
      surah: surah,
      verse: verse,
    ));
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

class _ExpandMatchesButton extends StatelessWidget {
  final bool expanded;
  final int totalCount;
  final VoidCallback onPressed;

  const _ExpandMatchesButton({
    required this.expanded,
    required this.totalCount,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final totalLabel = convertToArabicNumber('$totalCount');
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        style: TextButton.styleFrom(
          foregroundColor: palette.accentGreen,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        ),
        icon: Icon(expanded ? Icons.expand_less : Icons.expand_more, size: 18),
        label: Text(
          expanded ? 'عرض أقل' : 'عرض الكل ($totalLabel)',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        onPressed: onPressed,
      ),
    );
  }
}

class _MutashabihatMatchCard extends StatelessWidget {
  final int surah;
  final int verse;
  final int? endVerse;
  final List<WordIndexRange> ranges;
  final String? note;
  final bool mapWordRangesToGlyphs;
  final Color highlightColor;
  final VoidCallback onTap;

  const _MutashabihatMatchCard({
    required this.surah,
    required this.verse,
    this.endVerse,
    required this.ranges,
    this.note,
    this.mapWordRangesToGlyphs = true,
    required this.highlightColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final surahName = getSurahNameArabic(surah);
    final verseLabel = endVerse != null
        ? '${convertToArabicNumber('$verse')}-${convertToArabicNumber('$endVerse')}'
        : convertToArabicNumber('$verse');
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
