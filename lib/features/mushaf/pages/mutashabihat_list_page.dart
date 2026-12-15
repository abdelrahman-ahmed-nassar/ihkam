import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/qcf_text_helper.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/arabic_search.dart';
import '../../../core/widgets/pill_search_field.dart';
import '../../../core/widgets/sheet_handle.dart';
import '../../../core/widgets/surah_filter_chip.dart';
import '../../memorization/data/observation_repository.dart';
import '../../memorization/models/memorization_observation.dart';
import '../../memorization/widgets/mutashabihat_link_sheet.dart';
import '../data/mutashabihat_repository.dart';

enum _MutashabihatSort {
  mushafOrder('ترتيب المصحف'),
  mostRepeated('الأكثر تكراراً');

  final String labelAr;
  const _MutashabihatSort(this.labelAr);
}

enum _MutashabihatKind {
  all('الكل'),
  phrases('العبارات المشتركة'),
  similar('آيات قريبة'),
  personal('متشابهاتي');

  final String labelAr;
  const _MutashabihatKind(this.labelAr);
}

class _PersonalMutashabihatGroup {
  final PersonalMutashabihatGroup group;
  final Set<int> surahIds;
  final String normalizedSearchText;

  _PersonalMutashabihatGroup({
    required this.group,
    required this.surahIds,
    required this.normalizedSearchText,
  });

  factory _PersonalMutashabihatGroup.fromModel(PersonalMutashabihatGroup group) {
    final surahIds = <int>{};
    final textParts = <String>[group.name];
    for (final obs in group.observations) {
      surahIds.add(obs.start.surah);
      textParts.add(getSurahNameArabic(obs.start.surah));
      textParts.add(
        getVerse(obs.start.surah, obs.start.verse, verseEndSymbol: false),
      );
      if (obs.note != null && obs.note!.isNotEmpty) {
        textParts.add(obs.note!);
      }
    }
    return _PersonalMutashabihatGroup(
      group: group,
      surahIds: surahIds,
      normalizedSearchText: normalizeArabicForSearch(textParts.join(' ')),
    );
  }
}

sealed class _MutashabihatListItem {
  int get sortSurah;
  int get sortVerse;
  int get sortWordStart;
  int get repeatCount;
  int get ayahCount;
}

final class _PhraseListItem extends _MutashabihatListItem {
  final MutashabihatGlobalPhrase phrase;
  _PhraseListItem(this.phrase);

  @override
  int get sortSurah => phrase.matches.first.surah;
  @override
  int get sortVerse => phrase.matches.first.verse;
  @override
  int get sortWordStart => phrase.matches.first.ranges.first.start;
  @override
  int get repeatCount => phrase.totalCount;
  @override
  int get ayahCount => phrase.ayahCount;
}

final class _SimilarListItem extends _MutashabihatListItem {
  final SimilarAyahGlobalGroup group;
  _SimilarListItem(this.group);

  @override
  int get sortSurah => group.surah;
  @override
  int get sortVerse => group.verse;
  @override
  int get sortWordStart => 0;
  @override
  int get repeatCount => group.matches.length;
  @override
  int get ayahCount => group.matches.length;
}

final class _PersonalListItem extends _MutashabihatListItem {
  final _PersonalMutashabihatGroup item;
  _PersonalListItem(this.item);

  @override
  int get sortSurah => item.group.observations.isEmpty
      ? 1
      : item.group.observations.first.start.surah;
  @override
  int get sortVerse => item.group.observations.isEmpty
      ? 1
      : item.group.observations.first.start.verse;
  @override
  int get sortWordStart => item.group.observations.isEmpty
      ? 0
      : item.group.observations.first.start.wordIndex;
  @override
  int get repeatCount => item.group.observations.length;
  @override
  int get ayahCount => item.group.observations.length;
}

class _UngroupedPersonalObs {
  final MemorizationObservation observation;
  final String normalizedSearchText;

  _UngroupedPersonalObs({
    required this.observation,
    required this.normalizedSearchText,
  });

  factory _UngroupedPersonalObs.fromObservation(MemorizationObservation obs) {
    final parts = <String>[
      getSurahNameArabic(obs.start.surah),
      getVerse(obs.start.surah, obs.start.verse, verseEndSymbol: false),
      if (obs.note != null && obs.note!.isNotEmpty) obs.note!,
    ];
    return _UngroupedPersonalObs(
      observation: obs,
      normalizedSearchText: normalizeArabicForSearch(parts.join(' ')),
    );
  }
}

final class _UngroupedPersonalListItem extends _MutashabihatListItem {
  final _UngroupedPersonalObs item;
  _UngroupedPersonalListItem(this.item);

  @override
  int get sortSurah => item.observation.start.surah;
  @override
  int get sortVerse => item.observation.start.verse;
  @override
  int get sortWordStart => item.observation.start.wordIndex;
  @override
  int get repeatCount => 1;
  @override
  int get ayahCount => 1;
}

/// Full-screen index of all shared Mutashabihat phrases, with Arabic phrase
/// search, Surah filtering, sorting, and an occurrences sheet to jump to any ayah.
class MutashabihatListPage extends StatefulWidget {
  final MutashabihatRepository? repository;
  final ObservationRepository? observationRepository;

  const MutashabihatListPage({
    super.key,
    this.repository,
    this.observationRepository,
  });

  @override
  State<MutashabihatListPage> createState() => _MutashabihatListPageState();
}

class _MutashabihatListPageState extends State<MutashabihatListPage> {
  final TextEditingController _searchController = TextEditingController();
  late final MutashabihatRepository _repository;
  late final ObservationRepository _obsRepository;
  List<MutashabihatGlobalPhrase> _phrases = const [];
  List<SimilarAyahGlobalGroup> _similarGroups = const [];
  List<_PersonalMutashabihatGroup> _personalGroups = const [];
  List<_UngroupedPersonalObs> _ungroupedPersonal = const [];
  Map<int, int> _surahCounts = const {};
  String _query = '';
  int? _selectedSurah;
  _MutashabihatKind _kind = _MutashabihatKind.all;
  _MutashabihatSort _sort = _MutashabihatSort.mushafOrder;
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
    _searchController.dispose();
    super.dispose();
  }

  void _onLinksChanged() {
    if (mounted) _reloadPersonal();
  }

  Future<void> _reloadPersonal() async {
    final personalFuture = _fetchPersonalGroups();
    final ungroupedFuture = _fetchUngroupedPersonal();
    final personal = await personalFuture;
    final ungrouped = await ungroupedFuture;
    if (!mounted) return;
    setState(() {
      _personalGroups = personal;
      _ungroupedPersonal = ungrouped;
      _surahCounts =
          _countBySurah(_phrases, _similarGroups, personal, ungrouped);
    });
  }

  Future<List<_PersonalMutashabihatGroup>> _fetchPersonalGroups() async {
    try {
      final raw = await _obsRepository.getAllMutashabihatGroups();
      return raw
          .where((g) => g.observations.isNotEmpty)
          .map(_PersonalMutashabihatGroup.fromModel)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<_UngroupedPersonalObs>> _fetchUngroupedPersonal() async {
    try {
      final raw = await _obsRepository.getUngroupedMutashabihatObservations();
      return raw.map(_UngroupedPersonalObs.fromObservation).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _load() async {
    final phrasesFuture = _repository.getAll();
    final similarFuture = _repository.getAllSimilarAyahs();
    final personalFuture = _fetchPersonalGroups();
    final ungroupedFuture = _fetchUngroupedPersonal();
    final phrases = await phrasesFuture;
    final similar = await similarFuture;
    final personal = await personalFuture;
    final ungrouped = await ungroupedFuture;
    if (!mounted) return;
    setState(() {
      _phrases = phrases;
      _similarGroups = similar;
      _personalGroups = personal;
      _ungroupedPersonal = ungrouped;
      _surahCounts =
          _countBySurah(phrases, similar, personal, ungrouped);
      _loading = false;
    });
  }

  Map<int, int> _countBySurah(
    List<MutashabihatGlobalPhrase> phrases,
    List<SimilarAyahGlobalGroup> similar,
    List<_PersonalMutashabihatGroup> personal,
    List<_UngroupedPersonalObs> ungrouped,
  ) {
    final counts = <int, int>{};
    for (final item in phrases) {
      for (final surahId in item.surahIds) {
        counts[surahId] = (counts[surahId] ?? 0) + 1;
      }
    }
    for (final group in similar) {
      for (final surahId in group.surahIds) {
        counts[surahId] = (counts[surahId] ?? 0) + 1;
      }
    }
    for (final group in personal) {
      for (final surahId in group.surahIds) {
        counts[surahId] = (counts[surahId] ?? 0) + 1;
      }
    }
    for (final item in ungrouped) {
      final surahId = item.observation.start.surah;
      counts[surahId] = (counts[surahId] ?? 0) + 1;
    }
    return counts;
  }

  Future<void> _openPhraseOccurrences(MutashabihatGlobalPhrase phrase) =>
      _openSheet(_PhraseOccurrencesSheet(phrase: phrase));

  Future<void> _openSimilarOccurrences(SimilarAyahGlobalGroup group) =>
      _openSheet(_SimilarAyahOccurrencesSheet(group: group));

  Future<void> _openPersonalOccurrences(_PersonalMutashabihatGroup group) =>
      _openSheet(
        _PersonalMutashabihatOccurrencesSheet(
          item: group,
          repository: _obsRepository,
        ),
      );

  Future<void> _openSheet(Widget sheet) async {
    final target =
        await showModalBottomSheet<({int pageNumber, int surah, int verse})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.of(context).paperBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => sheet,
    );
    if (!mounted || target == null) return;
    Navigator.of(context).pop(target);
  }

  @override
  Widget build(BuildContext context) {
    final normalizedQuery = normalizeArabicForSearch(_query);
    final filtered = <_MutashabihatListItem>[];

    if (_kind == _MutashabihatKind.all || _kind == _MutashabihatKind.phrases) {
      for (final p in _phrases) {
        if (_selectedSurah != null && !p.surahIds.contains(_selectedSurah)) {
          continue;
        }
        if (normalizedQuery.isNotEmpty &&
            !p.normalizedSearchText.contains(normalizedQuery)) {
          continue;
        }
        filtered.add(_PhraseListItem(p));
      }
    }

    if (_kind == _MutashabihatKind.all || _kind == _MutashabihatKind.similar) {
      for (final g in _similarGroups) {
        if (_selectedSurah != null && !g.surahIds.contains(_selectedSurah)) {
          continue;
        }
        if (normalizedQuery.isNotEmpty &&
            !g.normalizedSearchText.contains(normalizedQuery)) {
          continue;
        }
        filtered.add(_SimilarListItem(g));
      }
    }

    if (_kind == _MutashabihatKind.all || _kind == _MutashabihatKind.personal) {
      for (final g in _personalGroups) {
        if (_selectedSurah != null && !g.surahIds.contains(_selectedSurah)) {
          continue;
        }
        if (normalizedQuery.isNotEmpty &&
            !g.normalizedSearchText.contains(normalizedQuery)) {
          continue;
        }
        filtered.add(_PersonalListItem(g));
      }
      for (final u in _ungroupedPersonal) {
        if (_selectedSurah != null &&
            u.observation.start.surah != _selectedSurah) {
          continue;
        }
        if (normalizedQuery.isNotEmpty &&
            !u.normalizedSearchText.contains(normalizedQuery)) {
          continue;
        }
        filtered.add(_UngroupedPersonalListItem(u));
      }
    }

    filtered.sort((a, b) {
      final aUngrouped = a is _UngroupedPersonalListItem ? 1 : 0;
      final bUngrouped = b is _UngroupedPersonalListItem ? 1 : 0;
      if (aUngrouped != bUngrouped) return aUngrouped.compareTo(bUngrouped);
      if (_sort == _MutashabihatSort.mostRepeated) {
        final countCmp = b.repeatCount.compareTo(a.repeatCount);
        if (countCmp != 0) return countCmp;
        final ayahCmp = b.ayahCount.compareTo(a.ayahCount);
        if (ayahCmp != 0) return ayahCmp;
      }
      final sCmp = a.sortSurah.compareTo(b.sortSurah);
      if (sCmp != 0) return sCmp;
      final vCmp = a.sortVerse.compareTo(b.sortVerse);
      if (vCmp != 0) return vCmp;
      return a.sortWordStart.compareTo(b.sortWordStart);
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
                  if (_similarGroups.isNotEmpty ||
                      _personalGroups.isNotEmpty ||
                      _ungroupedPersonal.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: _SegmentedControl<_MutashabihatKind>(
                        values: _MutashabihatKind.values,
                        selected: _kind,
                        labelOf: (v) => v.labelAr,
                        expandSegments: true,
                        onChanged: (v) => setState(() => _kind = v),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: Row(
                      children: [
                        if (_surahCounts.isNotEmpty) ...[
                          Flexible(
                            child: SurahFilterChip(
                              selectedSurah: _selectedSurah,
                              surahCounts: _surahCounts,
                              onSelectSurah: (surah) =>
                                  setState(() => _selectedSurah = surah),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        const Spacer(),
                        _SegmentedControl<_MutashabihatSort>(
                          values: _MutashabihatSort.values,
                          selected: _sort,
                          labelOf: (v) => v.labelAr,
                          compact: true,
                          onChanged: (v) => setState(() => _sort = v),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                _kind == _MutashabihatKind.personal &&
                                        _personalGroups.isEmpty &&
                                        _ungroupedPersonal.isEmpty
                                    ? 'لا توجد مواضع متشابهات مسجلة بعد.\nاضغط مطولاً على الكلمات في المصحف لتسجيل موضع «متشابهات».'
                                    : 'لا توجد متشابهات مطابقة.',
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
                              return switch (filtered[index]) {
                                _PhraseListItem(:final phrase) =>
                                  _MutashabihatPhraseCard(
                                    phrase: phrase,
                                    onTap: () => _openPhraseOccurrences(phrase),
                                  ),
                                _SimilarListItem(:final group) =>
                                  _SimilarAyahGroupCard(
                                    group: group,
                                    onTap: () => _openSimilarOccurrences(group),
                                  ),
                                _PersonalListItem(:final item) =>
                                  _PersonalMutashabihatCard(
                                    item: item,
                                    onTap: () => _openPersonalOccurrences(item),
                                  ),
                                _UngroupedPersonalListItem(:final item) =>
                                  _UngroupedPersonalCard(
                                    observation: item.observation,
                                    onTap: () => Navigator.of(context).pop((
                                      pageNumber: getPageNumber(
                                        item.observation.start.surah,
                                        item.observation.start.verse,
                                      ),
                                      surah: item.observation.start.surah,
                                      verse: item.observation.start.verse,
                                    )),
                                    onAddToGroup: () =>
                                        showMutashabihatLinkSheet(
                                      context: context,
                                      observation: item.observation,
                                      repository: _obsRepository,
                                    ),
                                  ),
                              };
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
                    return _OccurrenceMatchCard(
                      surah: match.surah,
                      verse: match.verse,
                      ranges: match.ranges,
                      highlightColor: highlightColor,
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

class _SimilarAyahGroupCard extends StatelessWidget {
  final SimilarAyahGlobalGroup group;
  final VoidCallback onTap;

  const _SimilarAyahGroupCard({
    required this.group,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final sourcePage = getPageNumber(group.surah, group.verse);
    final surahName = getSurahNameArabic(group.surah);
    final verseLabel = convertToArabicNumber('${group.verse}');
    final matchCountLabel = convertToArabicNumber('${group.matches.length}');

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
                      '$matchCountLabel آيات قريبة',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: ObservationType.mutashabihat.swatchColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$surahName • آية $verseLabel',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.accentGreen,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_left,
                    size: 18,
                    color: palette.mutedInk,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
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
            ],
          ),
        ),
      ),
    );
  }
}

class _SimilarAyahOccurrencesSheet extends StatelessWidget {
  final SimilarAyahGlobalGroup group;

  const _SimilarAyahOccurrencesSheet({required this.group});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final highlightColor = ObservationType.mutashabihat.markerColor;
    final sourcePage = getPageNumber(group.surah, group.verse);
    final surahName = getSurahNameArabic(group.surah);
    final verseLabel = convertToArabicNumber('${group.verse}');
    final matchCountLabel = convertToArabicNumber('${group.matches.length}');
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
                      '$surahName • آية $verseLabel ($matchCountLabel آيات قريبة)',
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
              ),
              const SizedBox(height: 10),
              Divider(color: palette.borderSubtle, height: 1),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  itemCount: group.matches.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final match = group.matches[index];
                    return _OccurrenceMatchCard(
                      surah: match.surah,
                      verse: match.verse,
                      endVerse: match.endVerse,
                      ranges: match.matchedRanges,
                      highlightColor: highlightColor,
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

class _OccurrenceMatchCard extends StatelessWidget {
  final int surah;
  final int verse;
  final int? endVerse;
  final List<WordIndexRange> ranges;
  final String? note;
  final bool mapWordRangesToGlyphs;
  final Color highlightColor;
  final VoidCallback? onRemove;

  const _OccurrenceMatchCard({
    required this.surah,
    required this.verse,
    this.endVerse,
    required this.ranges,
    this.note,
    this.mapWordRangesToGlyphs = true,
    required this.highlightColor,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final matchPage = getPageNumber(surah, verse);
    final surahName = getSurahNameArabic(surah);
    final verseLabel = endVerse != null
        ? '${convertToArabicNumber('$verse')}-${convertToArabicNumber('$endVerse')}'
        : convertToArabicNumber('$verse');

    return Material(
      color: palette.cardBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.of(context).pop((
          pageNumber: matchPage,
          surah: surah,
          verse: verse,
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

class _PersonalMutashabihatCard extends StatelessWidget {
  final _PersonalMutashabihatGroup item;
  final VoidCallback onTap;

  const _PersonalMutashabihatCard({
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
                      color: highlightColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$countLabel مواضع • $surahCountLabel سور',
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
        ),
      ),
    );
  }
}

class _UngroupedPersonalCard extends StatelessWidget {
  final MemorizationObservation observation;
  final VoidCallback onTap;
  final VoidCallback onAddToGroup;

  const _UngroupedPersonalCard({
    required this.observation,
    required this.onTap,
    required this.onAddToGroup,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final highlightColor = ObservationType.mutashabihat.markerColor;
    final page = getPageNumber(observation.start.surah, observation.start.verse);
    final surahName = getSurahNameArabic(observation.start.surah);
    final verseLabel = convertToArabicNumber('${observation.start.verse}');
    final ranges = observation.start.surah == observation.end.surah &&
            observation.start.verse == observation.end.verse
        ? [WordIndexRange(observation.start.wordIndex, observation.end.wordIndex)]
        : const <WordIndexRange>[];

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
                      '$surahName • آية $verseLabel',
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
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: onAddToGroup,
                  ),
                ],
              ),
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
        ),
      ),
    );
  }
}

class _PersonalMutashabihatOccurrencesSheet extends StatefulWidget {
  final _PersonalMutashabihatGroup item;
  final ObservationRepository repository;

  const _PersonalMutashabihatOccurrencesSheet({
    required this.item,
    required this.repository,
  });

  @override
  State<_PersonalMutashabihatOccurrencesSheet> createState() =>
      _PersonalMutashabihatOccurrencesSheetState();
}

class _PersonalMutashabihatOccurrencesSheetState
    extends State<_PersonalMutashabihatOccurrencesSheet> {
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
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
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
              ),
              const SizedBox(height: 8),
              Divider(color: palette.borderSubtle, height: 1),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  itemCount: _observations.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final obs = _observations[index];
                    final ranges = obs.start.surah == obs.end.surah &&
                            obs.start.verse == obs.end.verse
                        ? [
                            WordIndexRange(
                              obs.start.wordIndex,
                              obs.end.wordIndex,
                            ),
                          ]
                        : const <WordIndexRange>[];
                    return _OccurrenceMatchCard(
                      surah: obs.start.surah,
                      verse: obs.start.verse,
                      endVerse: obs.end.verse != obs.start.verse
                          ? obs.end.verse
                          : null,
                      ranges: ranges,
                      note: obs.note,
                      mapWordRangesToGlyphs: false,
                      highlightColor: highlightColor,
                      onRemove: () => _removeObservation(obs),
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

class _SegmentedControl<T> extends StatelessWidget {
  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;
  final bool expandSegments;
  final bool compact;

  const _SegmentedControl({
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onChanged,
    this.expandSegments = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Row(
        mainAxisSize: expandSegments ? MainAxisSize.max : MainAxisSize.min,
        children: [
          for (final value in values)
            _buildSegment(context, palette, value),
        ],
      ),
    );
  }

  Widget _buildSegment(BuildContext context, AppPalette palette, T value) {
    final isSelected = value == selected;
    final child = Material(
      color: isSelected ? palette.accentGreen : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: () => onChanged(value),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 8,
            vertical: compact ? 6 : 8,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              labelOf(value),
              textAlign: TextAlign.center,
              maxLines: 1,
              style: TextStyle(
                fontSize: compact ? 12 : 12.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? Colors.white : palette.ink,
              ),
            ),
          ),
        ),
      ),
    );
    return expandSegments ? Expanded(child: child) : child;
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
