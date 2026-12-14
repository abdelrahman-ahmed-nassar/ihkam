import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../data/observation_repository.dart';
import '../models/memorization_observation.dart';
import '../utils/observation_text_helper.dart';
import '../widgets/observations_list_tab.dart';

/// Full-screen review list for recorded memorization observations, with
/// verse/note search, type filter chips, and optional Surah filter.
class ObservationsPage extends StatefulWidget {
  final int? initialSurah;

  const ObservationsPage({super.key, this.initialSurah});

  @override
  State<ObservationsPage> createState() => _ObservationsPageState();
}

class _ObservationsPageState extends State<ObservationsPage> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  List<MemorizationObservation> _observations = const [];
  Map<int, ({String qcf, String searchText})> _snippetsById = const {};
  ObservationType? _selectedType;
  int? _selectedSurah;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _selectedSurah = widget.initialSurah;
    _loadObservations();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadObservations() async {
    final items = await ObservationRepository.instance.getAllObservations();
    final snippets = <int, ({String qcf, String searchText})>{
      for (final o in items)
        if (o.id != null)
          o.id!: (
            qcf: extractObservationQcfSnippet(o),
            searchText: extractObservationSearchText(o),
          ),
    };
    if (!mounted) return;
    setState(() {
      _observations = items;
      _snippetsById = snippets;
      _loading = false;
    });
  }

  Future<void> _deleteObservation(MemorizationObservation observation) async {
    final id = observation.id;
    if (id == null) return;
    await ObservationRepository.instance.deleteObservation(id);
    if (!mounted) return;
    setState(() {
      _observations = _observations.where((o) => o.id != id).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.paperBg,
        appBar: AppBar(
          backgroundColor: AppColors.paperBg,
          foregroundColor: AppColors.ink,
          elevation: 0,
          title: const Text(
            'مواضع الإحكام',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: TextField(
                controller: _searchController,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.ink, fontSize: 15),
                onChanged: (val) => setState(() => _query = val),
                decoration: InputDecoration(
                  hintText: 'الآية أو الملاحظة',
                  hintStyle:
                      const TextStyle(color: AppColors.mutedInk, fontSize: 15),
                  prefixIcon:
                      const Icon(Icons.search, color: AppColors.accentGreen),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(
                            Icons.close,
                            color: AppColors.mutedInk,
                            size: 20,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        )
                      : const SizedBox(width: 48),
                  filled: true,
                  fillColor: AppColors.paperBg,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: const BorderSide(color: AppColors.borderSubtle),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: const BorderSide(color: AppColors.accentGreen),
                  ),
                ),
              ),
            ),
            Expanded(
              child: ObservationsListTab(
                query: _query,
                loading: _loading,
                observations: _observations,
                snippetsById: _snippetsById,
                selectedType: _selectedType,
                selectedSurah: _selectedSurah,
                onSelectType: (t) => setState(() => _selectedType = t),
                onSelectSurah: (s) => setState(() => _selectedSurah = s),
                onSelectPage: (page) => Navigator.of(context).pop(page),
                onDeleteObservation: _deleteObservation,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
