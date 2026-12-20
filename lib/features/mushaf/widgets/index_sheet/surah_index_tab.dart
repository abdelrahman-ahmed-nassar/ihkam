import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../../core/quran/quran_metadata.dart';
import '../../../../core/utils/arabic_search.dart';
import 'index_auto_scroll.dart';
import 'index_pill_tile.dart';

class SurahIndexTab extends StatefulWidget {
  final String query;
  final int currentSurah;
  final ValueChanged<int> onSelectPage;

  const SurahIndexTab({
    super.key,
    required this.query,
    required this.currentSurah,
    required this.onSelectPage,
  });

  @override
  State<SurahIndexTab> createState() => _SurahIndexTabState();
}

class _SurahIndexTabState extends State<SurahIndexTab> {
  final IndexAutoScrollHelper _autoScroll = IndexAutoScrollHelper();

  @override
  void dispose() {
    _autoScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final normalizedQuery = normalizeArabicForSearch(widget.query);
    final items = surahMetadata.where((s) {
      if (normalizedQuery.isEmpty) return true;
      return s.searchKey.contains(normalizedQuery) ||
          '${s.id}'.contains(normalizedQuery);
    }).toList();

    final activeIndex = items.indexWhere((s) => s.id == widget.currentSurah);

    return LayoutBuilder(
      builder: (context, constraints) {
        final controller = _autoScroll.controllerFor(
          shouldAutoScroll: normalizedQuery.isEmpty && activeIndex > 0,
          computeInitialOffset: () => estimatePillListInitialOffset(
            context,
            activeIndex: activeIndex,
            viewportHeight: constraints.maxHeight,
          ),
        );

        return ListView.separated(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final surah = items[index];
            final isActive = surah.id == widget.currentSurah;
            return IndexPillTile(
              key: isActive ? _autoScroll.activeKey : null,
              label:
                  '${convertToArabicNumber('${surah.id}')}. ${surah.nameAr}',
              trailing: convertToArabicNumber('${surah.startPage}'),
              isActive: isActive,
              onTap: () => widget.onSelectPage(surah.startPage),
            );
          },
        );
      },
    );
  }
}
