import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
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
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.paperBg,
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
                  color: AppColors.borderSubtle,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'الفهرس',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              TabBar(
                controller: _tabController,
                indicatorSize: TabBarIndicatorSize.tab,
                labelColor: AppColors.ink,
                unselectedLabelColor: AppColors.mutedInk,
                labelStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
                indicator: const UnderlineTabIndicator(
                  borderSide:
                      BorderSide(color: AppColors.accentGreen, width: 3.5),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(3)),
                  insets: EdgeInsets.symmetric(horizontal: 24),
                ),
                dividerColor: AppColors.borderSubtle,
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
                  style: const TextStyle(color: AppColors.ink, fontSize: 15),
                  onChanged: (val) => setState(() => _query = val),
                  decoration: InputDecoration(
                    hintText: _tabHints[_tabController.index],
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
                      borderSide:
                          const BorderSide(color: AppColors.borderSubtle),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide:
                          const BorderSide(color: AppColors.accentGreen),
                    ),
                  ),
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
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
