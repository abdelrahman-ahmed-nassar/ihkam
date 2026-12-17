import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../data/analytics_repository.dart';
import '../models/analytics_summary.dart';
import '../models/observation_type.dart';
import '../widgets/analytics/juz_breakdown_section.dart';
import '../widgets/analytics/most_repeated_section.dart';
import '../widgets/analytics/overview_section.dart';
import '../widgets/analytics/surah_ranking_section.dart';
import '../widgets/analytics/weakest_pages_section.dart';
import '../widgets/observation_filter_bar.dart';

class AnalyticsPage extends StatefulWidget {
  final AnalyticsRepository? repository;

  const AnalyticsPage({super.key, this.repository});

  @override
  State<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends State<AnalyticsPage> {
  late final AnalyticsRepository _repository;
  ObservationType? _filterType;
  bool _activeOnly = false;
  AnalyticsSummary? _summary;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? AnalyticsRepository.instance;
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final summary = await _repository.loadSummary(
      filterType: _filterType,
      activeOnly: _activeOnly,
    );
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _loading = false;
    });
  }

  void _selectType(ObservationType? type) {
    if (_filterType == type) return;
    _filterType = type;
    _load();
  }

  void _toggleActiveOnly() {
    _activeOnly = !_activeOnly;
    _load();
  }

  void _jumpToPage(int page) {
    Navigator.of(context).pop(page);
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    final palette = AppColors.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الإحصائيات والتحليلات'),
      ),
      body: _loading && summary == null
          ? Center(
              child: CircularProgressIndicator(color: palette.accentGreen),
            )
          : summary == null || (!_activeOnly && summary.byType.isEmpty)
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'لا توجد مواضع إحكام مسجلة بعد.\nسجّل مواضع الإحكام على المصحف لعرض التحليلات.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: palette.mutedInk,
                        fontSize: 15,
                        height: 1.6,
                      ),
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(0, 8, 0, 28),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: OverviewSection(summary: summary),
                    ),
                    const SizedBox(height: 14),
                    ObservationFilterBar(
                      selectedType: _filterType,
                      onSelectType: _selectType,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: FilterChip(
                          label: const Text('قيد المراجعة فقط'),
                          selected: _activeOnly,
                          onSelected: (_) => _toggleActiveOnly(),
                          selectedColor: palette.accentGreen,
                          checkmarkColor: Colors.white,
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _activeOnly ? Colors.white : palette.ink,
                          ),
                          backgroundColor: palette.cardBg,
                          side: BorderSide(
                            color: _activeOnly
                                ? palette.accentGreen
                                : palette.borderSubtle,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: summary.byType.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 32),
                              child: Text(
                                'أحسنت! لا توجد مواضع قيد المراجعة حالياً.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: palette.mutedInk,
                                  fontSize: 15,
                                  height: 1.6,
                                ),
                              ),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (summary.mostRepeated.isNotEmpty) ...[
                                  MostRepeatedSection(
                                    observations: summary.mostRepeated,
                                    onJumpToPage: _jumpToPage,
                                  ),
                                  const SizedBox(height: 18),
                                ],
                                SurahRankingSection(
                                  surahs: summary.surahStats,
                                  onLoadSurahObservations: (surahId) =>
                                      _repository.getObservationsForSurah(
                                    surahId,
                                    filterType: _filterType,
                                    activeOnly: _activeOnly,
                                  ),
                                  onJumpToPage: _jumpToPage,
                                ),
                                const SizedBox(height: 18),
                                WeakestPagesSection(
                                  pages: summary.weakestPages,
                                  onJumpToPage: _jumpToPage,
                                ),
                                const SizedBox(height: 18),
                                JuzBreakdownSection(
                                  juzStats: summary.juzStats,
                                  onJumpToPage: _jumpToPage,
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
    );
  }
}
