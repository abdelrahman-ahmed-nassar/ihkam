import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../../core/quran/quran_metadata.dart';
import '../../../../core/utils/arabic_search.dart';
import 'index_pill_tile.dart';

class JuzIndexTab extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final normalizedQuery = normalizeArabicForSearch(query);
    final items = juzMetadata.where((j) {
      if (normalizedQuery.isEmpty) return true;
      final label = normalizeArabicForSearch(j.nameAr);
      return label.contains(normalizedQuery) || '${j.id}'.contains(normalizedQuery);
    }).toList();

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final juz = items[index];
        return IndexPillTile(
          label: '${convertToArabicNumber('${juz.id}')}. ${juz.nameAr}',
          trailing: convertToArabicNumber('${juz.startPage}'),
          isActive: juz.id == currentJuz,
          onTap: () => onSelectPage(juz.startPage),
        );
      },
    );
  }
}
