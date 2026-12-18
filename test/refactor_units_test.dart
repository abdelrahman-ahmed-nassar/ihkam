import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ihkam/core/quran/qcf_text_helper.dart';
import 'package:ihkam/core/utils/arabic_formatters.dart';
import 'package:ihkam/features/memorization/models/memorization_observation.dart';
import 'package:ihkam/features/mushaf/controllers/self_test_reveal_state.dart';
import 'package:ihkam/features/mushaf/data/mutashabihat_repository.dart';
import 'package:ihkam/features/mushaf/models/mutashabihat_list_items.dart';
import 'package:ihkam/features/mushaf/utils/mushaf_overlay_calculator.dart';
import 'package:ihkam/features/mushaf/utils/mushaf_word_hit_tester.dart';

void main() {
  group('ArabicFormatters', () {
    test('formats surahAyahLabel for single and range ayahs', () {
      expect(ArabicFormatters.surahAyahLabel(1, 2), 'الفاتحة • آية ٢');
      expect(
        ArabicFormatters.surahAyahLabel(2, 10, endVerse: 12),
        'البقرة • آية ١٠-١٢',
      );
      expect(
        ArabicFormatters.surahAyahLabel(2, 10, endVerse: 10),
        'البقرة • آية ١٠',
      );
    });

    test('formats surahRangeLabel across null, single, and range cases', () {
      expect(ArabicFormatters.surahRangeLabel(null, null), '');
      expect(ArabicFormatters.surahRangeLabel(1, null), 'الفاتحة');
      expect(ArabicFormatters.surahRangeLabel(1, 1), 'الفاتحة');
      expect(ArabicFormatters.surahRangeLabel(1, 2), 'الفاتحة — البقرة');
    });

    test('formats relativeDate for today, yesterday, and older dates', () {
      final now = DateTime(2026, 5, 10, 14, 30);
      expect(ArabicFormatters.relativeDate(DateTime(2026, 5, 10), now: now), 'اليوم');
      expect(ArabicFormatters.relativeDate(DateTime(2026, 5, 9), now: now), 'أمس');
      expect(
        ArabicFormatters.relativeDate(DateTime(2026, 5, 1), now: now),
        '٢٠٢٦/٥/١',
      );
    });
  });

  group('SelfTestRevealState', () {
    test('reveals ayahs sequentially on a page and hides them cleanly', () {
      final state = SelfTestRevealState();
      expect(state.isAyahRevealed(1, 1), isFalse);

      // Page 1 has Al-Fatihah 1:1..7 (7 ayahs).
      for (var v = 1; v <= 7; v++) {
        expect(state.revealNextForPage(1), isTrue);
        expect(state.isAyahRevealed(1, v), isTrue);
      }
      expect(state.revealNextForPage(1), isFalse);

      expect(state.hidePage(1), isTrue);
      expect(state.isAyahRevealed(1, 1), isFalse);
      expect(state.hidePage(1), isFalse);
    });
  });

  group('MushafOverlayCalculator', () {
    test('merges adjacent underline segments on the same line and splits across gaps/colors', () {
      final obs = MemorizationObservation.normalized(
        pageNumber: 1,
        a: const WordPosition(surah: 1, verse: 1, wordIndex: 0),
        b: const WordPosition(surah: 1, verse: 1, wordIndex: 1),
        type: ObservationType.mistake,
      );
      final boxes = [
        WordHitBox(
          position: const WordPosition(surah: 1, verse: 1, wordIndex: 0),
          rect: const Rect.fromLTWH(100, 10, 30, 20),
        ),
        WordHitBox(
          position: const WordPosition(surah: 1, verse: 1, wordIndex: 1),
          rect: const Rect.fromLTWH(68, 10, 30, 20), // RTL adjacent, gap = 2
        ),
        WordHitBox(
          position: const WordPosition(surah: 1, verse: 1, wordIndex: 2),
          rect: const Rect.fromLTWH(20, 10, 30, 20),
        ),
      ];

      final segments = MushafOverlayCalculator.computeUnderlineSegments(
        boxes: boxes,
        observations: [obs],
        showGharib: true,
        gharibGlyphRanges: const {
          '1:1': [WordIndexRange(2, 2)],
        },
        isAyahRevealed: (_, _) => true,
      );

      expect(segments.length, 2);
      expect(segments[0].rect, const Rect.fromLTWH(68, 10, 62, 20));
      expect(segments[1].rect, const Rect.fromLTWH(20, 10, 30, 20));
    });
  });

  group('filterAndSortMutashabihatItems', () {
    test('filters by kind, surah, and query and sorts by repeatCount', () {
      final p1 = MutashabihatGlobalPhrase(
        id: '1',
        sourceSurah: 2,
        sourceVerse: 10,
        sourceRanges: const [WordIndexRange(0, 1)],
        surahCount: 2,
        ayahCount: 2,
        totalCount: 2,
        matches: const [
          MutashabihatMatch(
            surah: 2,
            verse: 10,
            ranges: [WordIndexRange(0, 1)],
          ),
        ],
        surahIds: const {2},
        normalizedSearchText: 'في قلوبهم مرض',
      );
      final p2 = MutashabihatGlobalPhrase(
        id: '2',
        sourceSurah: 3,
        sourceVerse: 5,
        sourceRanges: const [WordIndexRange(0, 1)],
        surahCount: 4,
        ayahCount: 5,
        totalCount: 6,
        matches: const [
          MutashabihatMatch(
            surah: 3,
            verse: 5,
            ranges: [WordIndexRange(0, 1)],
          ),
        ],
        surahIds: const {3},
        normalizedSearchText: 'ان الله',
      );

      final all = filterAndSortMutashabihatItems(
        phrases: [p1, p2],
        similarGroups: const [],
        personalGroups: const [],
        ungroupedPersonal: const [],
        kind: MutashabihatKind.phrases,
        sort: MutashabihatSort.mostRepeated,
        selectedSurah: null,
        query: '',
      );
      expect(all.length, 2);
      expect((all.first as PhraseListItem).phrase.id, '2');

      final filtered = filterAndSortMutashabihatItems(
        phrases: [p1, p2],
        similarGroups: const [],
        personalGroups: const [],
        ungroupedPersonal: const [],
        kind: MutashabihatKind.phrases,
        sort: MutashabihatSort.mushafOrder,
        selectedSurah: 2,
        query: 'قلوبهم',
      );
      expect(filtered.length, 1);
      expect((filtered.first as PhraseListItem).phrase.id, '1');
    });
  });
}
