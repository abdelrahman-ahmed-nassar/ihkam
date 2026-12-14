import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/pill_search_field.dart';
import '../../../../core/widgets/sheet_handle.dart';
import 'ayah_search_tab.dart';
import 'juz_index_tab.dart';
import 'page_index_tab.dart';
import 'surah_index_tab.dart';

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
  String _query = '';

  static const _tabHints = ['السورة', 'الجزء', 'الصفحة', 'ابحث عن كلمة أو آية...'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 3),
    );
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _selectPage(int page) => Navigator.of(context).pop(page);

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Container(
      decoration: BoxDecoration(
          color: palette.paperBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              const SizedBox(height: 10),
              const SheetHandle(),
              const SizedBox(height: 12),
              Text(
                'الفهرس',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
              const SizedBox(height: 12),
              TabBar(
                controller: _tabController,
                indicatorSize: TabBarIndicatorSize.tab,
                labelColor: palette.ink,
                unselectedLabelColor: palette.mutedInk,
                labelStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
                indicator: UnderlineTabIndicator(
                  borderSide:
                      BorderSide(color: palette.accentGreen, width: 3.5),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(3)),
                  insets: const EdgeInsets.symmetric(horizontal: 24),
                ),
                dividerColor: palette.borderSubtle,
                tabs: const [
                  Tab(text: 'السورة'),
                  Tab(text: 'الجزء'),
                  Tab(text: 'الصفحة'),
                  Tab(text: 'البحث'),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: PillSearchField(
                  controller: _searchController,
                  hintText: _tabHints[_tabController.index],
                  query: _query,
                  onChanged: (val) => setState(() => _query = val),
                  onClear: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    SurahIndexTab(
                      query: _query,
                      currentSurah: widget.currentSurah,
                      onSelectPage: _selectPage,
                    ),
                    JuzIndexTab(
                      query: _query,
                      currentJuz: widget.currentJuz,
                      onSelectPage: _selectPage,
                    ),
                    PageIndexTab(
                      query: _query,
                      currentPage: widget.currentPage,
                      onSelectPage: _selectPage,
                    ),
                    AyahSearchTab(
                      query: _query,
                      onSelectPage: _selectPage,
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
