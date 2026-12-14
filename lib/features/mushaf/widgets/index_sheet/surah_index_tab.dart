import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../../core/quran/quran_metadata.dart';
import '../../../../core/utils/arabic_search.dart';
import 'index_pill_tile.dart';

class SurahIndexTab extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final normalizedQuery = normalizeArabicForSearch(query);
    final items = surahMetadata.where((s) {
      if (normalizedQuery.isEmpty) return true;
      final name = normalizeArabicForSearch(getSurahNameArabic(s.id));
      return name.contains(normalizedQuery) || '${s.id}'.contains(normalizedQuery);
    }).toList();

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final surah = items[index];
        return IndexPillTile(
          label:
              '${convertToArabicNumber('${surah.id}')}. ${getSurahNameArabic(surah.id)}',
          trailing: convertToArabicNumber('${surah.startPage}'),
          isActive: surah.id == currentSurah,
          onTap: () => onSelectPage(surah.startPage),
        );
      },
    );
  }
}
