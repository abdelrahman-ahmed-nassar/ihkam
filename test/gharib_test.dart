import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ihkam/core/theme/app_theme.dart';
import 'package:ihkam/features/mushaf/data/gharib_repository.dart';
import 'package:ihkam/features/mushaf/utils/qcf_page_span_builder.dart';
import 'package:ihkam/features/mushaf/widgets/ayah_gharib_tab.dart';

void main() {
  test('GharibRepository returns word-meaning entries for an ayah', () async {
    final repo = GharibRepository.withMap({
      '78:1': [
        {
          'word': 'عَمَّ',
          'meaning': 'عَنْ أيِّ شَيءٍ.',
          'startWord': 0,
          'endWord': 0,
        },
        {
          'word': 'يَتَسَآءَلُونَ',
          'meaning': 'يَسْأَلُ بعضُ كُفّارِ قُريشٍ بَعْضًا.',
          'startWord': 1,
          'endWord': 1,
        },
      ],
    });

    final entries = await repo.getForAyah(78, 1);
    expect(entries.length, 2);
    expect(entries[0].word, 'عَمَّ');
    expect(entries[0].meaning, 'عَنْ أيِّ شَيءٍ.');
    expect(entries[0].startWord, 0);
    expect(entries[0].endWord, 0);
    expect(entries[1].word, 'يَتَسَآءَلُونَ');
    expect(entries[1].startWord, 1);
    expect(entries[1].endWord, 1);

    final missing = await repo.getForAyah(999, 1);
    expect(missing, isEmpty);

    final ranges = await repo.getWordRangesForAyah(78, 1);
    expect(ranges.length, 2);
    expect(ranges[0].start, 0);
    expect(ranges[0].end, 0);
    expect(ranges[1].start, 1);
    expect(ranges[1].end, 1);
  });

  testWidgets('AyahGharibTab displays word cards and empty state', (tester) async {
    final repo = GharibRepository.withMap({
      '78:6': [
        {'word': 'مِهَـٰدࣰا', 'meaning': 'مُمَهَّدَةً لَكُم كالفِراشِ.'},
      ],
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: AyahGharibTab(
            surah: 78,
            verse: 6,
            repository: repo,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(GharibRepository.sourceTitleAr), findsOneWidget);
    expect(find.text('﴿مِهَـٰدࣰا﴾'), findsOneWidget);
    expect(find.text('مُمَهَّدَةً لَكُم كالفِراشِ.'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: AyahGharibTab(
            surah: 78,
            verse: 999,
            repository: repo,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('لا توجد كلمات غريبة مسجلة في هذه الآية.'), findsOneWidget);
  });

  test('GharibRepository.getGlyphRangesForPage resolves and caches page ranges', () async {
    final repo = GharibRepository.withMap({
      '78:1': [
        {
          'word': 'عَمَّ',
          'meaning': 'عَنْ أيِّ شَيءٍ.',
          'startWord': 0,
          'endWord': 0,
        },
      ],
    });
    final pageData = QcfPageData.forPage(582);
    final first = await repo.getGlyphRangesForPage(pageData);
    final second = await repo.getGlyphRangesForPage(pageData);
    expect(identical(first, second), isTrue);
    expect(first['78:1'], isNotEmpty);
  });
}
