import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:qcf_quran/qcf_quran.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quran_index_sheet.dart';

class QuranPage extends StatefulWidget {
  static const lastPageKey = 'last_read_page';

  final int initialPageNumber;

  const QuranPage({super.key, this.initialPageNumber = 1});

  static int clampPage(int? page) => (page ?? 1).clamp(1, totalPagesCount);

  @override
  State<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends State<QuranPage> {
  late int _currentPage;
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _currentPage = QuranPage.clampPage(widget.initialPageNumber);
    _pageController = PageController(initialPage: _currentPage - 1);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _savePage(int page) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(QuranPage.lastPageKey, page);
  }

  ({int surah, int juz}) _currentMeta() {
    final entries = getPageData(_currentPage);
    if (entries.isEmpty) return (surah: 1, juz: 1);
    final first = entries.first as Map;
    final surah = int.parse(first['surah'].toString());
    final startVerse = int.parse(first['start'].toString());
    final juz = getJuzNumber(surah, startVerse);
    return (surah: surah, juz: juz > 0 ? juz : 1);
  }

  Future<void> _openIndex(int initialTabIndex) async {
    final meta = _currentMeta();
    final targetPage = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.92,
        child: QuranIndexSheet(
          initialTabIndex: initialTabIndex,
          currentPage: _currentPage,
          currentSurah: meta.surah,
          currentJuz: meta.juz,
        ),
      ),
    );

    if (targetPage != null && targetPage != _currentPage) {
      final clamped = QuranPage.clampPage(targetPage);
      _pageController.jumpToPage(clamped - 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final meta = _currentMeta();
    final surahLabel =
        '${convertToArabicNumber('${meta.surah}')} ${getSurahNameArabic(meta.surah)} (${convertToArabicNumber('${getVerseCount(meta.surah)}')})';
    final pageLabel = convertToArabicNumber('$_currentPage');
    final juzLabel = 'الجزء ${convertToArabicNumber('${meta.juz}')}';

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Directionality(
              textDirection: TextDirection.rtl,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: _HudTapItem(
                          label: surahLabel,
                          onTap: () => _openIndex(0),
                        ),
                      ),
                    ),
                    _HudTapItem(
                      label: pageLabel,
                      onTap: () => _openIndex(2),
                    ),
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: _HudTapItem(
                          label: juzLabel,
                          onTap: () => _openIndex(1),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final mq = MediaQuery.of(context);
                  final baseFontSize = mq.size.width < 360
                      ? 20.0
                      : mq.size.width >= 600
                          ? 15.0
                          : 23.1;
                  final verseHeight =
                      ((constraints.maxHeight * 0.97) /
                              (15 * baseFontSize * 1.sp * 1.h))
                          .clamp(1.0, 2.35);
                  return MediaQuery(
                    data: mq.copyWith(
                      size: constraints.biggest,
                      padding: EdgeInsets.zero,
                    ),
                    child: PageviewQuran(
                      controller: _pageController,
                      initialPageNumber: _currentPage,
                      sp: 1.sp,
                      h: 1.h,
                      theme: QcfThemeData(verseHeight: verseHeight),
                      onPageChanged: (page) {
                        setState(() => _currentPage = page);
                        _savePage(page);
                      },
                    ),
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

class _HudTapItem extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _HudTapItem({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 13,
            color: Color(0xFF4A4239),
            fontWeight: FontWeight.w500,
            decoration: TextDecoration.underline,
            decorationStyle: TextDecorationStyle.dotted,
            decorationColor: Color(0xFFA89F92),
          ),
        ),
      ),
    );
  }
}
