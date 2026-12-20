import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_controller.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../models/word_selection_mode.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/pill_search_field.dart';
import '../../../core/widgets/pill_segmented_control.dart';
import '../../../core/widgets/surah_filter_chip.dart';
import '../../memorization/data/observation_repository.dart';
import '../../memorization/widgets/mutashabihat_link_sheet.dart';
import '../data/mutashabihat_repository.dart';
import '../models/mutashabihat_list_items.dart';
import '../widgets/mutashabihat_list_cards.dart';
import '../widgets/mutashabihat_occurrence_sheets.dart';

/// Full-screen index of all shared Mutashabihat phrases, near-similar ayahs,
/// and personal Mutashabihat groups, with Arabic search, Surah filter, and sort.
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
  List<PersonalMutashabihatEntry> _personalGroups = const [];
  List<UngroupedPersonalEntry> _ungroupedPersonal = const [];
  Map<int, int> _surahCounts = const {};
  String _query = '';
  int? _selectedSurah;
  MutashabihatKind _kind = MutashabihatKind.all;
  MutashabihatSort _sort = MutashabihatSort.mushafOrder;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? MutashabihatRepository.instance;
    _obsRepository =
        widget.observationRepository ?? ObservationRepository.instance;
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
      _surahCounts = countMutashabihatBySurah(
        phrases: _phrases,
        similar: _similarGroups,
        personal: personal,
        ungrouped: ungrouped,
      );
    });
  }

  Future<List<PersonalMutashabihatEntry>> _fetchPersonalGroups() async {
    try {
      final raw = await _obsRepository.getAllMutashabihatGroups();
      return raw
          .where((g) => g.observations.isNotEmpty)
          .map(PersonalMutashabihatEntry.fromModel)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<UngroupedPersonalEntry>> _fetchUngroupedPersonal() async {
    try {
      final raw = await _obsRepository.getUngroupedMutashabihatObservations();
      return raw.map(UngroupedPersonalEntry.fromObservation).toList();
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
      _surahCounts = countMutashabihatBySurah(
        phrases: phrases,
        similar: similar,
        personal: personal,
        ungrouped: ungrouped,
      );
      _loading = false;
    });
  }

  Future<void> _openSheet(Widget sheet) async {
    final target =
        await showAppBottomSheet<({int pageNumber, int surah, int verse})>(
      context: context,
      builder: (_) => sheet,
    );
    if (!mounted || target == null) return;
    Navigator.of(context).pop(target);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final filtered = filterAndSortMutashabihatItems(
      phrases: _phrases,
      similarGroups: _similarGroups,
      personalGroups: _personalGroups,
      ungroupedPersonal: _ungroupedPersonal,
      kind: _kind,
      sort: _sort,
      selectedSurah: _selectedSurah,
      query: _query,
    );

    final emptyPersonal = _kind == MutashabihatKind.personal &&
        _personalGroups.isEmpty &&
        _ungroupedPersonal.isEmpty;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: palette.paperBg,
        appBar: AppBar(title: const Text('المتشابهات')),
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
                      child: PillSegmentedControl<MutashabihatKind>(
                        values: MutashabihatKind.values,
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
                        PillSegmentedControl<MutashabihatSort>(
                          values: MutashabihatSort.values,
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
                        ? AppEmptyState(
                            message: emptyPersonal
                                ? (AppThemeController.maybeOf(context)
                                            ?.wordSelectionMode ==
                                        WordSelectionMode.longPress
                                    ? 'لا توجد مواضع متشابهات مسجلة بعد.\nاضغط مطولاً على الكلمات في المصحف لتسجيل موضع «متشابهات».'
                                    : 'لا توجد مواضع متشابهات مسجلة بعد.\nاضغط على أي كلمة في المصحف لتحديدها وتسجيل موضع «متشابهات».')
                                : 'لا توجد متشابهات مطابقة.',
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) =>
                                _buildItem(context, filtered[index]),
                          ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildItem(BuildContext context, MutashabihatListItem item) {
    return switch (item) {
      PhraseListItem(:final phrase) => MutashabihatPhraseCard(
          phrase: phrase,
          onTap: () => _openSheet(PhraseOccurrencesSheet(phrase: phrase)),
        ),
      SimilarListItem(:final group) => SimilarAyahGroupCard(
          group: group,
          onTap: () => _openSheet(SimilarAyahOccurrencesSheet(group: group)),
        ),
      PersonalListItem(:final item) => PersonalMutashabihatCard(
          item: item,
          onTap: () => _openSheet(
            PersonalMutashabihatOccurrencesSheet(
              item: item,
              repository: _obsRepository,
            ),
          ),
        ),
      UngroupedPersonalListItem(:final item) => UngroupedPersonalCard(
          observation: item.observation,
          onTap: () => Navigator.of(context).pop((
            pageNumber: getPageNumber(
              item.observation.start.surah,
              item.observation.start.verse,
            ),
            surah: item.observation.start.surah,
            verse: item.observation.start.verse,
          )),
          onAddToGroup: () => showMutashabihatLinkSheet(
            context: context,
            observation: item.observation,
            repository: _obsRepository,
          ),
        ),
    };
  }
}
