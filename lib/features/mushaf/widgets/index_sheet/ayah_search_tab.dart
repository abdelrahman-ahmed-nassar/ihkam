import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../../core/quran/qcf_text_helper.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/surah_filter_chip.dart';
import '../../data/quran_search_service.dart';

/// Ayah search tab inside [QuranIndexSheet], powered by [QuranSearchService].
class AyahSearchTab extends StatefulWidget {
  final String query;
  final ValueChanged<int> onSelectPage;

  const AyahSearchTab({
    super.key,
    required this.query,
    required this.onSelectPage,
  });

  @override
  State<AyahSearchTab> createState() => _AyahSearchTabState();
}

class _AyahSearchTabState extends State<AyahSearchTab> {
  Timer? _debounce;
  int? _selectedSurah;
  bool _isWarming = false;
  QuranSearchResponse _response = QuranSearchResponse.empty;

  @override
  void initState() {
    super.initState();
    final service = QuranSearchService.instance;
    if (!service.isReady) {
      _isWarming = true;
      service.warmUp().then((_) {
        if (!mounted) return;
        setState(() => _isWarming = false);
        if (widget.query.trim().isNotEmpty) {
          _runSearch();
        }
      });
    } else if (widget.query.trim().isNotEmpty) {
      _response = service.search(widget.query, surahFilter: _selectedSurah);
    }
  }

  @override
  void didUpdateWidget(covariant AyahSearchTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) {
      if (widget.query.trim().isEmpty) {
        _debounce?.cancel();
        setState(() {
          _selectedSurah = null;
          _response = QuranSearchResponse.empty;
        });
      } else {
        _debounce?.cancel();
        _debounce = Timer(const Duration(milliseconds: 120), _runSearch);
      }
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _runSearch() async {
    if (!mounted) return;
    final service = QuranSearchService.instance;
    if (!service.isReady) {
      setState(() => _isWarming = true);
      await service.warmUp();
      if (!mounted) return;
      _isWarming = false;
    }
    final res = service.search(
      widget.query,
      surahFilter: _selectedSurah,
    );
    setState(() => _response = res);
  }

  void _selectSurah(int? surah) {
    setState(() => _selectedSurah = surah);
    _runSearch();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final trimmed = widget.query.trim();

    if (trimmed.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            'اكتب كلمة أو عبارة للبحث في آيات القرآن الكريم',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.6,
              color: palette.mutedInk,
            ),
          ),
        ),
      );
    }

    if (_isWarming) {
      return Center(
        child: CircularProgressIndicator(color: palette.accentGreen),
      );
    }

    if (QuranSearchService.instance.isQueryTooShort(widget.query)) {
      return Center(
        child: Text(
          'اكتب حرفين على الأقل للبحث',
          style: TextStyle(
            fontSize: 15,
            color: palette.mutedInk,
          ),
        ),
      );
    }

    return Column(
      children: [
        if (_response.surahCounts.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                SurahFilterChip(
                  selectedSurah: _selectedSurah,
                  surahCounts: _response.surahCounts,
                  onSelectSurah: _selectSurah,
                ),
                const Spacer(),
                Text(
                  _response.totalCount > _response.results.length
                      ? 'عرض ${convertToArabicNumber('${_response.results.length}')} من ${convertToArabicNumber('${_response.totalCount}')} نتيجة'
                      : '${convertToArabicNumber('${_response.totalCount}')} نتيجة',
                  style: TextStyle(
                    fontSize: 13,
                    color: palette.mutedInk,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        Expanded(child: _buildResultsList(palette)),
      ],
    );
  }

  Widget _buildResultsList(AppPalette palette) {
    if (_response.results.isEmpty) {
      if (_selectedSurah != null && _response.surahCounts.isNotEmpty) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'لا توجد نتائج في هذه السورة',
                style: TextStyle(
                  fontSize: 15,
                  color: palette.mutedInk,
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => _selectSurah(null),
                child: Text(
                  'عرض نتائج كل السور',
                  style: TextStyle(
                    color: palette.accentGreen,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        );
      }

      return Center(
        child: Text(
          'لا توجد نتائج مطابقة',
          style: TextStyle(
            fontSize: 15,
            color: palette.mutedInk,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      itemCount: _response.results.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = _response.results[index];
        return _SearchResultCard(
          result: item,
          onTap: () => widget.onSelectPage(item.page),
        );
      },
    );
  }
}

class _SearchResultCard extends StatelessWidget {
  final QuranSearchResult result;
  final VoidCallback onTap;

  const _SearchResultCard({
    required this.result,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final surahName = getSurahNameArabic(result.surah);
    final ayahNum = convertToArabicNumber('${result.verse}');
    final pageNum = convertToArabicNumber('${result.page}');

    return Material(
      color: palette.cardBg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    'سورة $surahName • آية $ayahNum',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: palette.accentGreen,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'ص $pageNum',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.mutedInk,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontFamily: qcfPageFont(result.page),
                    package: 'qcf_quran',
                    fontSize: 21,
                    height: 1.75,
                    color: palette.ink,
                  ),
                  children: buildHighlightedAyahSpans(
                    surah: result.surah,
                    verse: result.verse,
                    highlightRanges: result.matchedWordRanges,
                    highlightColor: palette.accentGreen.withValues(alpha: 0.2),
                  ),
                ),
                textAlign: TextAlign.right,
                textDirection: TextDirection.rtl,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
