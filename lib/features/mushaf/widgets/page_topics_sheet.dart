import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/pill_segmented_control.dart';
import '../data/topics_repository.dart';

enum _PageTopicsTab {
  pageTopics(labelAr: 'موضوعات الصفحة'),
  legend(labelAr: 'دليل الألوان (٢١)');

  final String labelAr;
  const _PageTopicsTab({required this.labelAr});
}

/// Shows a modal bottom sheet listing all thematic topics on [pageNumber] and
/// the 21-color category legend grouped under the 7 thematic families.
/// Returns `(surah, verse)` if the user taps a topic on the page to highlight it.
Future<({int surah, int verse})?> showPageTopicsSheet({
  required BuildContext context,
  required int pageNumber,
  TopicsRepository? topicsRepository,
}) {
  return showAppBottomSheet<({int surah, int verse})>(
    context: context,
    builder: (ctx) => _PageTopicsSheetContent(
      pageNumber: pageNumber,
      topicsRepository: topicsRepository ?? TopicsRepository.instance,
    ),
  );
}

class _PageTopicsSheetContent extends StatefulWidget {
  final int pageNumber;
  final TopicsRepository topicsRepository;

  const _PageTopicsSheetContent({
    required this.pageNumber,
    required this.topicsRepository,
  });

  @override
  State<_PageTopicsSheetContent> createState() =>
      _PageTopicsSheetContentState();
}

class _PageTopicsSheetContentState extends State<_PageTopicsSheetContent> {
  _PageTopicsTab _activeTab = _PageTopicsTab.pageTopics;
  bool _isLoading = true;
  String? _loadError;
  List<QuranTopicEntry> _pageTopics = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    final topics =
        await widget.topicsRepository.getTopicsForPage(widget.pageNumber);
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _loadError = widget.topicsRepository.isLoaded
          ? null
          : (widget.topicsRepository.lastError ?? 'تعذر تحميل بيانات الموضوعات');
      _pageTopics = topics;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final pageLabel = convertToArabicNumber('${widget.pageNumber}');

    return Directionality(
      textDirection: TextDirection.rtl,
      child: AppSheetShell(
        heightFactor: 0.78,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                children: [
                  Icon(
                    Icons.palette_outlined,
                    size: 20,
                    color: palette.ink,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'التفصيل الموضوعي — صفحة $pageLabel',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: palette.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: PillSegmentedControl<_PageTopicsTab>(
                values: _PageTopicsTab.values,
                selected: _activeTab,
                labelOf: (t) => t.labelAr,
                expandSegments: true,
                onChanged: (tab) => setState(() => _activeTab = tab),
              ),
            ),
            Divider(color: palette.borderSubtle, height: 1),
            Expanded(
              child: _activeTab == _PageTopicsTab.pageTopics
                  ? _buildPageTopicsTab(palette)
                  : _buildLegendTab(palette),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPageTopicsTab(AppPalette palette) {
    if (_isLoading) {
      return Center(
        child: CircularProgressIndicator(
          color: palette.accentGreen,
          strokeWidth: 2.5,
        ),
      );
    }
    if (_loadError != null) {
      return _buildErrorState(palette);
    }
    final topics = _pageTopics;
    if (topics.isEmpty) {
      return Center(
        child: Text(
          'لا توجد موضوعات مسجلة لهذه الصفحة',
          style: TextStyle(fontSize: 14, color: palette.mutedInk),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: topics.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final entry = topics[index];
        final swatch = entry.colorFor(isDark: palette.isDark);
        final surahName = getSurahNameArabic(entry.surah);

        return Material(
          color: palette.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: palette.borderSubtle),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).pop((
              surah: entry.surah,
              verse: entry.firstAyah,
            )),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 8, color: swatch),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: swatch,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: palette.ink.withValues(alpha: 0.25),
                                    width: 0.6,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'سورة $surahName • ${entry.verseRangeLabelAr}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: palette.mutedInk,
                                  ),
                                ),
                              ),
                              if (entry.isSubTopic)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: swatch.withValues(alpha: 0.35),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'موضوع فرعي',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: palette.ink,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            entry.topic,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.5,
                              fontWeight: FontWeight.w600,
                              color: palette.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            entry.category,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: palette.mutedInk,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLegendTab(AppPalette palette) {
    if (_isLoading) {
      return Center(
        child: CircularProgressIndicator(
          color: palette.accentGreen,
          strokeWidth: 2.5,
        ),
      );
    }
    if (_loadError != null) {
      return _buildErrorState(palette);
    }
    final families = widget.topicsRepository.families;
    if (families.isEmpty) {
      return Center(
        child: Text(
          'لا توجد بيانات للألوان',
          style: TextStyle(fontSize: 14, color: palette.mutedInk),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: families.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index == families.length) {
          return Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'المصدر: ${TopicsRepository.sourceTitleAr} — دار غار حراء، دمشق.',
              style: TextStyle(
                fontSize: 12,
                color: palette.mutedInk,
                height: 1.5,
              ),
            ),
          );
        }

        final family = families[index];
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: palette.cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                family.family,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: palette.ink,
                ),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < family.categories.length; i++) ...[
                if (i > 0) const SizedBox(height: 6),
                _LegendCategoryRow(
                  category: family.categories[i],
                  palette: palette,
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildErrorState(AppPalette palette) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'تعذر تحميل ملف التفصيل الموضوعي',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: palette.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _loadError ?? '',
              textAlign: TextAlign.center,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: palette.mutedInk),
            ),
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: palette.accentGreen,
                foregroundColor: Colors.white,
              ),
              onPressed: _load,
              child: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendCategoryRow extends StatelessWidget {
  final TopicCategoryInfo category;
  final AppPalette palette;

  const _LegendCategoryRow({
    required this.category,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final swatch = category.colorFor(isDark: palette.isDark);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 18,
          height: 18,
          margin: const EdgeInsets.only(top: 2),
          decoration: BoxDecoration(
            color: swatch,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color: palette.ink.withValues(alpha: 0.25),
              width: 0.7,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            category.category,
            style: TextStyle(
              fontSize: 13,
              color: palette.ink,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
