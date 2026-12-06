import 'package:flutter/material.dart';
import 'package:qcf_quran_plus/qcf_quran_plus.dart';

import '../arabic_number.dart';
import '../index/mushaf_index_data.dart';
import '../mushaf_location.dart';

class ReadingStatus extends StatelessWidget {
  const ReadingStatus({
    super.key,
    required this.location,
    required this.onOpenIndex,
  });

  final MushafLocation location;
  final ValueChanged<MushafIndexTab> onOpenIndex;

  @override
  Widget build(BuildContext context) {
    final surah = getSurahNameArabic(location.surah);
    final surahNumber = arabicNumber(location.surah);
    final verseCount = arabicNumber(getVerseCount(location.surah));
    final pageNumber = arabicNumber(location.page);
    final juzNumber = arabicNumber(location.juz);
    final quarter = arabicNumber(location.quarterInJuz);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 8),
        child: Row(
          children: [
            Expanded(
              child: _statusButton(
                label: '$surahNumber $surah ($verseCount)',
                tooltip: 'فهرس السور',
                tab: MushafIndexTab.surah,
                alignment: AlignmentDirectional.centerStart,
              ),
            ),
            _statusButton(
              label: pageNumber,
              tooltip: 'فهرس الصفحات',
              tab: MushafIndexTab.page,
              alignment: AlignmentDirectional.center,
              underline: true,
            ),
            Expanded(
              child: _statusButton(
                label: 'الجزء $juzNumber · $quarter/٨',
                tooltip: 'فهرس الأجزاء',
                tab: MushafIndexTab.juz,
                alignment: AlignmentDirectional.centerEnd,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusButton({
    required String label,
    required String tooltip,
    required MushafIndexTab tab,
    required AlignmentDirectional alignment,
    bool underline = false,
  }) {
    return Tooltip(
      message: tooltip,
      child: TextButton(
        onPressed: () => onOpenIndex(tab),
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: alignment,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: underline
              ? const TextStyle(decoration: TextDecoration.underline)
              : null,
        ),
      ),
    );
  }
}
