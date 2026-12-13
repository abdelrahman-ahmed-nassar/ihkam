import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

const _paperBg = Color(0xFFFCF7EE);
const _cardBg = Color(0xFFF3EDE2);
const _inkColor = Color(0xFF4A4239);
const _mutedInk = Color(0xFF7D7469);
const _accentGreen = Color(0xFF5D6D36);
const _borderSubtle = Color(0xFFDCD3C4);

/// Normalizes Arabic text and converts Arabic-Indic digits to Western digits
/// for forgiving search matching.
String _normalizeForSearch(String input) {
  const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
  var out = input.trim().toLowerCase();
  for (var i = 0; i < arabicDigits.length; i++) {
    out = out.replaceAll(arabicDigits[i], '$i');
  }
  return out
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '')
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي');
}

/// Computes the starting Mushaf page (1..604) for each Juz (1..30).
List<int> _computeJuzStartPages() {
  final starts = List<int>.filled(totalJuzCount, 1);
  final seen = <int>{};
  for (var page = 1; page <= totalPagesCount; page++) {
    final entries = getPageData(page);
    if (entries.isEmpty) continue;
    final first = entries.first as Map;
    final surah = int.parse(first['surah'].toString());
    final startVerse = int.parse(first['start'].toString());
    final juz = getJuzNumber(surah, startVerse);
    if (juz >= 1 && juz <= totalJuzCount && seen.add(juz)) {
      starts[juz - 1] = page;
    }
    if (seen.length == totalJuzCount) break;
  }
  return starts;
}

class QuranIndexSheet extends StatefulWidget {
  final int initialTabIndex;
  final int currentPage;
  final int currentSurah;
  final int currentJuz;

  const QuranIndexSheet({
    super.key,
    required this.initialTabIndex,
    required this.currentPage,
    required this.currentSurah,
    required this.currentJuz,
  });

  @override
  State<QuranIndexSheet> createState() => _QuranIndexSheetState();
}

class _QuranIndexSheetState extends State<QuranIndexSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  late final List<int> _juzStartPages;
  String _query = '';

  static const _tabHints = ['السورة', 'الجزء', 'الصفحة'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() {});
      }
    });
    _juzStartPages = _computeJuzStartPages();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _selectPage(int page) {
    Navigator.of(context).pop(page);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        decoration: const BoxDecoration(
          color: _paperBg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: _borderSubtle,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'الفهرس',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: _inkColor,
                ),
              ),
              const SizedBox(height: 12),
              TabBar(
                controller: _tabController,
                labelColor: _inkColor,
                unselectedLabelColor: _mutedInk,
                labelStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
                indicator: const UnderlineTabIndicator(
                  borderSide: BorderSide(color: _accentGreen, width: 3.5),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(3)),
                  insets: EdgeInsets.symmetric(horizontal: 24),
                ),
                dividerColor: _borderSubtle,
                tabs: const [
                  Tab(text: 'السورة'),
                  Tab(text: 'الجزء'),
                  Tab(text: 'الصفحة'),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: TextField(
                  controller: _searchController,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: _inkColor, fontSize: 15),
                  onChanged: (val) => setState(() => _query = val),
                  decoration: InputDecoration(
                    hintText: _tabHints[_tabController.index],
                    hintStyle: const TextStyle(color: _mutedInk, fontSize: 15),
                    prefixIcon: const Icon(Icons.search, color: _accentGreen),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(
                              Icons.close,
                              color: _mutedInk,
                              size: 20,
                            ),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          )
                        : const SizedBox(width: 48),
                    filled: true,
                    fillColor: _paperBg,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: const BorderSide(color: _borderSubtle),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: const BorderSide(color: _accentGreen),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildSurahList(),
                    _buildJuzList(),
                    _buildPageGrid(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSurahList() {
    final normalizedQuery = _normalizeForSearch(_query);
    final surahs = <int>[];
    for (var s = 1; s <= totalSurahCount; s++) {
      if (normalizedQuery.isEmpty) {
        surahs.add(s);
      } else {
        final name = _normalizeForSearch(getSurahNameArabic(s));
        if (name.contains(normalizedQuery) || '$s'.contains(normalizedQuery)) {
          surahs.add(s);
        }
      }
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      itemCount: surahs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final surah = surahs[index];
        final isActive = surah == widget.currentSurah;
        final label =
            '${convertToArabicNumber('$surah')}. ${getSurahNameArabic(surah)}';
        final page = getPageNumber(surah, 1);

        return _IndexPillTile(
          label: label,
          trailing: convertToArabicNumber('$page'),
          isActive: isActive,
          onTap: () => _selectPage(page),
        );
      },
    );
  }

  Widget _buildJuzList() {
    final normalizedQuery = _normalizeForSearch(_query);
    final juzs = <int>[];
    for (var j = 1; j <= totalJuzCount; j++) {
      if (normalizedQuery.isEmpty) {
        juzs.add(j);
      } else {
        final label = _normalizeForSearch('جزء $j');
        if (label.contains(normalizedQuery) || '$j'.contains(normalizedQuery)) {
          juzs.add(j);
        }
      }
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      itemCount: juzs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final juz = juzs[index];
        final isActive = juz == widget.currentJuz;
        final startPage = _juzStartPages[juz - 1];

        return _IndexPillTile(
          label: 'جزء ${convertToArabicNumber('$juz')}',
          trailing: convertToArabicNumber('$startPage'),
          isActive: isActive,
          centerLabel: true,
          onTap: () => _selectPage(startPage),
        );
      },
    );
  }

  Widget _buildPageGrid() {
    final normalizedQuery = _normalizeForSearch(_query);
    final pages = <int>[];
    for (var p = 1; p <= totalPagesCount; p++) {
      if (normalizedQuery.isEmpty || '$p'.contains(normalizedQuery)) {
        pages.add(p);
      }
    }

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 14,
        crossAxisSpacing: 18,
        childAspectRatio: 1.55,
      ),
      itemCount: pages.length,
      itemBuilder: (context, index) {
        final page = pages[index];
        final isActive = page == widget.currentPage;
        return _PageBookTile(
          page: page,
          isActive: isActive,
          onTap: () => _selectPage(page),
        );
      },
    );
  }
}

class _IndexPillTile extends StatelessWidget {
  final String label;
  final String trailing;
  final bool isActive;
  final bool centerLabel;
  final VoidCallback onTap;

  const _IndexPillTile({
    required this.label,
    required this.trailing,
    required this.isActive,
    this.centerLabel = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: isActive
            ? const BorderSide(color: _accentGreen, width: 1.4)
            : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  textAlign: centerLabel ? TextAlign.center : TextAlign.start,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    color: _inkColor,
                  ),
                ),
              ),
              Text(
                trailing,
                style: const TextStyle(
                  fontSize: 13,
                  color: _mutedInk,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PageBookTile extends StatelessWidget {
  final int page;
  final bool isActive;
  final VoidCallback onTap;

  const _PageBookTile({
    required this.page,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isOdd = page.isOdd;
    final pageLabel = convertToArabicNumber('$page');

    Widget half({required bool filled}) {
      return Expanded(
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: filled ? _accentGreen : _paperBg,
            border: Border.all(
              color: isActive ? _inkColor : _accentGreen,
              width: isActive ? 1.8 : 1.2,
            ),
          ),
          child: filled
              ? Text(
                  pageLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                )
              : null,
        ),
      );
    }

    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            half(filled: isOdd),
            half(filled: !isOdd),
          ],
        ),
      ),
    );
  }
}
