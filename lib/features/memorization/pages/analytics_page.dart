import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../data/analytics_repository.dart';
import '../models/analytics_summary.dart';
import '../models/observation_type.dart';
import '../widgets/analytics/juz_breakdown_section.dart';
import '../widgets/analytics/overview_section.dart';
import '../widgets/analytics/surah_ranking_section.dart';
import '../widgets/analytics/weakest_pages_section.dart';
import '../widgets/observation_filter_bar.dart';

class AnalyticsPage extends StatefulWidget {
  const AnalyticsPage({super.key});

  @override
  State<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends State<AnalyticsPage> {
  ObservationType? _filterType;
  AnalyticsSummary? _summary;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final summary =
        await AnalyticsRepository.instance.loadSummary(filterType: _filterType);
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

  void _jumpToPage(int page) {
    Navigator.of(context).pop(page);
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.paperBg,
        appBar: AppBar(
          backgroundColor: AppColors.paperBg,
          foregroundColor: AppColors.ink,
          elevation: 0,
          title: const Text(
            'الإحصائيات والتحليلات',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: _loading && summary == null
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.accentGreen),
              )
            : summary == null || summary.byType.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'لا توجد مواضع إحكام مسجلة بعد.\nسجّل مواضع الإحكام على المصحف لعرض التحليلات.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.mutedInk,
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
                      const SizedBox(height: 18),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SurahRankingSection(
                              surahs: summary.surahStats,
                              filterType: _filterType,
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
      ),
    );
  }
}
