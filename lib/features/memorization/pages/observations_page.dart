import 'package:flutter/material.dart';

import '../../../core/utils/arabic_search.dart';
import '../../../core/widgets/pill_search_field.dart';
import '../data/observation_repository.dart';
import '../models/memorization_observation.dart';
import '../utils/observation_text_helper.dart';
import '../widgets/observations_list_tab.dart';

/// Full-screen review list for recorded memorization observations, with
/// verse/note search, type filter chips, and optional Surah filter.
class ObservationsPage extends StatefulWidget {
  final int? initialSurah;
  final ObservationRepository? repository;

  const ObservationsPage({super.key, this.initialSurah, this.repository});

  @override
  State<ObservationsPage> createState() => _ObservationsPageState();
}

class _ObservationsPageState extends State<ObservationsPage> {
  final TextEditingController _searchController = TextEditingController();
  late final ObservationRepository _repository;
  String _query = '';
  List<MemorizationObservation> _observations = const [];
  Map<int, ({String qcf, String normalizedSearchText})> _snippetsById =
      const {};
  Map<int, int> _surahCounts = const {};
  ObservationType? _selectedType;
  int? _selectedSurah;
  bool? _masteryFilter;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? ObservationRepository.instance;
    _selectedSurah = widget.initialSurah;
    _loadObservations();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadObservations() async {
    final items = await _repository.getAllObservations();
    final snippets = <int, ({String qcf, String normalizedSearchText})>{
      for (final o in items)
        if (o.id != null)
          o.id!: (
            qcf: extractObservationQcfSnippet(o),
            normalizedSearchText:
                normalizeArabicForSearch(extractObservationSearchText(o)),
          ),
    };
    if (!mounted) return;
    setState(() {
      _observations = items;
      _snippetsById = snippets;
      _surahCounts = _countBySurah(items);
      _loading = false;
    });
  }

  Map<int, int> _countBySurah(List<MemorizationObservation> items) {
    final counts = <int, int>{};
    for (final o in items) {
      counts[o.start.surah] = (counts[o.start.surah] ?? 0) + 1;
    }
    return counts;
  }

  Future<void> _deleteObservation(MemorizationObservation observation) async {
    final id = observation.id;
    if (id == null) return;
    await _repository.deleteObservation(id);
    if (!mounted) return;
    final remaining = _observations.where((o) => o.id != id).toList();
    setState(() {
      _observations = remaining;
      _surahCounts = _countBySurah(remaining);
    });
  }

  Future<void> _incrementRepeat(MemorizationObservation observation) async {
    final id = observation.id;
    if (id == null) return;
    final nextCount = await _repository.incrementRepeatCount(id);
    if (!mounted) return;
    setState(() {
      _observations = [
        for (final o in _observations)
          if (o.id == id)
            o.copyWith(repeatCount: nextCount, isMastered: false)
          else
            o,
      ];
    });
  }

  Future<void> _toggleMastered(MemorizationObservation observation) async {
    final id = observation.id;
    if (id == null) return;
    final nextMastered = !observation.isMastered;
    await _repository.setMastered(id, nextMastered);
    if (!mounted) return;
    setState(() {
      _observations = [
        for (final o in _observations)
          if (o.id == id) o.copyWith(isMastered: nextMastered) else o,
      ];
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('مواضع الإحكام'),
      ),
      body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: PillSearchField(
                controller: _searchController,
                hintText: 'الآية أو الملاحظة',
                query: _query,
                onChanged: (val) => setState(() => _query = val),
                onClear: () {
                  _searchController.clear();
                  setState(() => _query = '');
                },
              ),
            ),
            Expanded(
              child: ObservationsListTab(
                query: _query,
                loading: _loading,
                observations: _observations,
                snippetsById: _snippetsById,
                surahCounts: _surahCounts,
                selectedType: _selectedType,
                selectedSurah: _selectedSurah,
                masteryFilter: _masteryFilter,
                onSelectType: (t) => setState(() => _selectedType = t),
                onSelectSurah: (s) => setState(() => _selectedSurah = s),
                onSelectMastery: (m) => setState(() => _masteryFilter = m),
                onSelectPage: (page) => Navigator.of(context).pop(page),
                onDeleteObservation: _deleteObservation,
                onIncrementRepeat: _incrementRepeat,
                onToggleMastered: _toggleMastered,
              ),
            ),
          ],
        ),
    );
  }
}
