import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/qcf_text_helper.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/arabic_search.dart';
import '../../../core/widgets/pill_search_field.dart';
import '../../../core/widgets/sheet_handle.dart';
import '../../../core/widgets/surah_filter_chip.dart';
import '../../memorization/models/observation_type.dart';
import '../data/mutashabihat_repository.dart';

enum _MutashabihatSort {
  mushafOrder('ترتيب المصحف'),
  mostRepeated('الأكثر تكراراً');

  final String labelAr;
  const _MutashabihatSort(this.labelAr);
}

/// Full-screen index of all shared Mutashabihat phrases, with Arabic phrase
/// search, Surah filtering, sorting, and an occurrences sheet to jump to any ayah.
class MutashabihatListPage extends StatefulWidget {
  final MutashabihatRepository? repository;

  const MutashabihatListPage({super.key, this.repository});

  @override
  State<MutashabihatListPage> createState() => _MutashabihatListPageState();
}

class _MutashabihatListPageState extends State<MutashabihatListPage> {
  final TextEditingController _searchController = TextEditingController();
  late final MutashabihatRepository _repository;
  List<MutashabihatGlobalPhrase> _phrases = const [];
  Map<int, int> _surahCounts = const {};
  String _query = '';
  int? _selectedSurah;
  _MutashabihatSort _sort = _MutashabihatSort.mushafOrder;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? MutashabihatRepository.instance;
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final items = await _repository.getAll();
    if (!mounted) return;
    setState(() {
      _phrases = items;
      _surahCounts = _countBySurah(items);
      _loading = false;
    });
  }

  Map<int, int> _countBySurah(List<MutashabihatGlobalPhrase> items) {
    final counts = <int, int>{};
    for (final item in items) {
      for (final surahId in item.surahIds) {
        counts[surahId] = (counts[surahId] ?? 0) + 1;
      }
    }
    return counts;
  }

  Future<void> _openOccurrences(MutashabihatGlobalPhrase phrase) async {
    final target =
        await showModalBottomSheet<({int pageNumber, int surah, int verse})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.of(context).paperBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _PhraseOccurrencesSheet(phrase: phrase),
    );
    if (!mounted || target == null) return;
    Navigator.of(context).pop(target);
  }

  @override
  Widget build(BuildContext context) {
    final normalizedQuery = normalizeArabicForSearch(_query);
    final filtered = _phrases.where((p) {
      if (_selectedSurah != null && !p.surahIds.contains(_selectedSurah)) {
        return false;
      }
      if (normalizedQuery.isNotEmpty &&
          !p.normalizedSearchText.contains(normalizedQuery)) {
        return false;
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      if (_sort == _MutashabihatSort.mostRepeated) {
        final countCmp = b.totalCount.compareTo(a.totalCount);
        if (countCmp != 0) return countCmp;
        final ayahCmp = b.ayahCount.compareTo(a.ayahCount);
        if (ayahCmp != 0) return ayahCmp;
      }
      final aFirst = a.matches.first;
      final bFirst = b.matches.first;
      final sCmp = aFirst.surah.compareTo(bFirst.surah);
      if (sCmp != 0) return sCmp;
      final vCmp = aFirst.verse.compareTo(bFirst.verse);
      if (vCmp != 0) return vCmp;
      return aFirst.ranges.first.start.compareTo(bFirst.ranges.first.start);
    });

    final palette = AppColors.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: palette.paperBg,
        appBar: AppBar(
          backgroundColor: palette.paperBg,
          elevation: 0,
          scrolledUnderElevation: 0,
          iconTheme: IconThemeData(color: palette.ink),
          title: Text(
            'المتشابهات',
            style: TextStyle(
              color: palette.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        body: _loading
            ? Center(
                child: CircularProgressIndicator(color: palette.accentGreen),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: PillSearchField(
                      controller: _searchController,
                      query: _query,
                      hintText: 'ابحث في المتشابهات...',
                      onChanged: (v) => setState(() => _query = v),
                      onClear: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    ),
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Row(
                      children: [
                        if (_surahCounts.isNotEmpty) ...[
                          SurahFilterChip(
                            selectedSurah: _selectedSurah,
                            surahCounts: _surahCounts,
                            onSelectSurah: (surah) =>
                                setState(() => _selectedSurah = surah),
                          ),
                          const SizedBox(width: 8),
                        ],
                        for (final sortOption in _MutashabihatSort.values) ...[
                          ChoiceChip(
                            label: Text(
                              sortOption.labelAr,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: _sort == sortOption
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: _sort == sortOption
                                    ? Colors.white
                                    : palette.ink,
                              ),
                            ),
                            selected: _sort == sortOption,
                            selectedColor: palette.accentGreen,
                            backgroundColor: palette.cardBg,
                            showCheckmark: false,
                            side: BorderSide(
                              color: _sort == sortOption
                                  ? palette.accentGreen
                                  : palette.borderSubtle,
                            ),
                            onSelected: (_) =>
                                setState(() => _sort = sortOption),
                          ),
                          if (sortOption != _MutashabihatSort.values.last)
                            const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                'لا توجد متشابهات مطابقة.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: palette.mutedInk,
                                  fontSize: 15,
                                  height: 1.6,
                                ),
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final phrase = filtered[index];
                              return _MutashabihatPhraseCard(
                                phrase: phrase,
                                onTap: () => _openOccurrences(phrase),
                              );
                            },
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _MutashabihatPhraseCard extends StatelessWidget {
  final MutashabihatGlobalPhrase phrase;
  final VoidCallback onTap;

  const _MutashabihatPhraseCard({
    required this.phrase,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final sourcePage = getPageNumber(phrase.sourceSurah, phrase.sourceVerse);
    final ayahCountLabel = convertToArabicNumber('${phrase.ayahCount}');
    final surahCountLabel = convertToArabicNumber('${phrase.surahCount}');
    final phraseQcf = _extractPhraseQcf(phrase);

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
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: ObservationType.mutashabihat.markerColor,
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
                  const Spacer(),
                  Icon(
                    Icons.chevron_left,
                    size: 18,
                    color: palette.mutedInk,
                  ),
                ],
              ),
              if (phraseQcf.isNotEmpty) ...[
                const SizedBox(height: 8),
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
        ),
      ),
    );
  }
}

class _PhraseOccurrencesSheet extends StatelessWidget {
  final MutashabihatGlobalPhrase phrase;

  const _PhraseOccurrencesSheet({required this.phrase});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final highlightColor = ObservationType.mutashabihat.markerColor;
    final ayahCountLabel = convertToArabicNumber('${phrase.ayahCount}');
    final surahCountLabel = convertToArabicNumber('${phrase.surahCount}');
    final sourcePage = getPageNumber(phrase.sourceSurah, phrase.sourceVerse);
    final phraseQcf = _extractPhraseQcf(phrase);
    final sheetHeight = MediaQuery.sizeOf(context).height * 0.7;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: sheetHeight,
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
              ),
              const SizedBox(height: 10),
              Divider(color: palette.borderSubtle, height: 1),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  itemCount: phrase.matches.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final match = phrase.matches[index];
                    final matchPage = getPageNumber(match.surah, match.verse);
                    final surahName = getSurahNameArabic(match.surah);
                    final verseLabel = convertToArabicNumber('${match.verse}');

                    return Material(
                      color: palette.cardBg,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => Navigator.of(context).pop((
                          pageNumber: matchPage,
                          surah: match.surah,
                          verse: match.verse,
                        )),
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
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _extractPhraseQcf(MutashabihatGlobalPhrase phrase) {
  final glyphs = extractQcfGlyphs(phrase.sourceSurah, phrase.sourceVerse);
  if (glyphs.isEmpty || phrase.sourceRanges.isEmpty) return '';
  final mapped = mapUthmaniWordRangesToQcfGlyphRanges(
    surah: phrase.sourceSurah,
    verse: phrase.sourceVerse,
    glyphCount: glyphs.length,
    wordRanges: phrase.sourceRanges,
  );
  if (mapped.isEmpty) return '';
  final start = mapped.first.start.clamp(0, glyphs.length - 1);
  final end = (mapped.first.end + 1).clamp(start + 1, glyphs.length);
  return glyphs.sublist(start, end).join();
}
