import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../../core/quran/quran_metadata.dart';
import '../../../../core/utils/arabic_search.dart';
import 'index_auto_scroll.dart';
import 'index_pill_tile.dart';

class JuzIndexTab extends StatefulWidget {
  final String query;
  final int currentJuz;
  final ValueChanged<int> onSelectPage;

  const JuzIndexTab({
    super.key,
    required this.query,
    required this.currentJuz,
    required this.onSelectPage,
  });

  @override
  State<JuzIndexTab> createState() => _JuzIndexTabState();
}

class _JuzIndexTabState extends State<JuzIndexTab> {
  final IndexAutoScrollHelper _autoScroll = IndexAutoScrollHelper();

  @override
  void dispose() {
    _autoScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final normalizedQuery = normalizeArabicForSearch(widget.query);
    final items = juzMetadata.where((j) {
      if (normalizedQuery.isEmpty) return true;
      return j.searchKey.contains(normalizedQuery) ||
          '${j.id}'.contains(normalizedQuery);
    }).toList();

    final activeIndex = items.indexWhere((j) => j.id == widget.currentJuz);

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
            final juz = items[index];
            final isActive = juz.id == widget.currentJuz;
            return IndexPillTile(
              key: isActive ? _autoScroll.activeKey : null,
              label: '${convertToArabicNumber('${juz.id}')}. ${juz.nameAr}',
              trailing: convertToArabicNumber('${juz.startPage}'),
              isActive: isActive,
              onTap: () => widget.onSelectPage(juz.startPage),
            );
          },
        );
      },
    );
  }
}
