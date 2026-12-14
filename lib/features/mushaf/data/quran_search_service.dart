import 'dart:isolate';

import 'package:madyan_arabic_normalize/madyan_arabic_normalize.dart';
import 'package:madyan_quran_search/madyan_quran_search.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/qcf_text_helper.dart';

/// A single ranked Quran search hit.
class QuranSearchResult {
  final int surah;
  final int verse;
  final int page;
  final int score;
  final List<WordIndexRange> matchedWordRanges;

  const QuranSearchResult({
    required this.surah,
    required this.verse,
    required this.page,
    required this.score,
    required this.matchedWordRanges,
  });
}

/// Aggregated Quran search output including total matches and per-Surah counts.
class QuranSearchResponse {
  final List<QuranSearchResult> results;
  final int totalCount;
  final Map<int, int> surahCounts;

  const QuranSearchResponse({
    required this.results,
    required this.totalCount,
    required this.surahCounts,
  });

  static const empty = QuranSearchResponse(
    results: [],
    totalCount: 0,
    surahCounts: {},
  );
}

class _IndexedAyah {
  final int surah;
  final int verse;
  final int page;
  final String uthmaniText;
  final String searchKey;

  const _IndexedAyah({
    required this.surah,
    required this.verse,
    required this.page,
    required this.uthmaniText,
    required this.searchKey,
  });
}

/// Offline Arabic Quran search engine powered by `madyan_quran_search`
/// over `qcf_quran`'s Uthmani verse text.
///
/// Uses `madyan_quran_search`'s Quranic mode (`strict: false`), which folds
/// diacritics, Quranic marks, hamza/alef/dagger-alef variants, Uthmani
/// `صلوة/زكوة` spellings, and Arabic proclitics (`و ف ب ل ك ال`), then ranks
/// matches by exact phrase, word order, and proximity.
class QuranSearchService {
  QuranSearchService._();

  static final QuranSearchService instance = QuranSearchService._();

  static const _proclitic = r'(?:[وفبلك]?(?:ال)?|[وف]?[بلك]?)';

  List<_IndexedAyah>? _index;
  Future<void>? _warmingFuture;

  /// Whether the in-memory search index has finished building.
  bool get isReady => _index != null;

  /// Returns `true` when [query] has non-whitespace characters but no
  /// searchable words (e.g. only 1-letter words).
  bool isQueryTooShort(String query) =>
      query.trim().isNotEmpty && queryWords(query).isEmpty;

  /// Builds the 6,236-ayah index on a background [Isolate] if not yet ready.
  Future<void> warmUp() {
    if (_index != null) return Future.value();
    return _warmingFuture ??= Isolate.run(_buildIndex).then((built) {
      _index ??= built;
    }).whenComplete(() {
      _warmingFuture = null;
    });
  }

  static List<_IndexedAyah> _buildIndex() {
    final pageByAyah = <int, int>{};
    for (var page = 1; page <= totalPagesCount; page++) {
      for (final raw in getPageData(page)) {
        final entry = raw as Map;
        final surah = entry['surah'] as int;
        final start = entry['start'] as int;
        final end = entry['end'] as int;
        for (var verse = start; verse <= end; verse++) {
          pageByAyah[surah * 1000 + verse] = page;
        }
      }
    }

    final built = <_IndexedAyah>[];
    for (var surah = 1; surah <= totalSurahCount; surah++) {
      final verseCount = getVerseCount(surah);
      for (var verse = 1; verse <= verseCount; verse++) {
        final uthmaniText = getVerse(surah, verse, verseEndSymbol: false);
        built.add(
          _IndexedAyah(
            surah: surah,
            verse: verse,
            page: pageByAyah[surah * 1000 + verse] ??
                getPageNumber(surah, verse),
            uthmaniText: uthmaniText,
            searchKey: normalizeArabic(uthmaniText).toLowerCase(),
          ),
        );
      }
    }
    return built;
  }

  List<_IndexedAyah> _ensureIndex() => _index ??= _buildIndex();

  /// Searches all 6,236 ayahs for [query], optionally filtered to [surahFilter].
  QuranSearchResponse search(
    String query, {
    int? surahFilter,
    int limit = 100,
  }) {
    final words = queryWords(query);
    if (words.isEmpty) return QuranSearchResponse.empty;

    final index = _ensureIndex();
    final phrase = words.length > 1
        ? RegExp('(?:^|\\s)$_proclitic${words.map(RegExp.escape).join(' ')}')
        : null;

    final allMatches = <({_IndexedAyah ayah, int score})>[];
    final surahCounts = <int, int>{};

    for (final item in index) {
      final score = relevance(item.searchKey, words, phrase: phrase);
      if (score <= 0) continue;

      surahCounts[item.surah] = (surahCounts[item.surah] ?? 0) + 1;
      if (surahFilter != null && item.surah != surahFilter) continue;
      allMatches.add((ayah: item, score: score));
    }

    if (allMatches.isEmpty) {
      return QuranSearchResponse(
        results: const [],
        totalCount: 0,
        surahCounts: surahCounts,
      );
    }

    allMatches.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      final bySurah = a.ayah.surah.compareTo(b.ayah.surah);
      if (bySurah != 0) return bySurah;
      return a.ayah.verse.compareTo(b.ayah.verse);
    });

    final wordMatchers = [
      for (final w in words) RegExp('^$_proclitic${RegExp.escape(w)}'),
    ];

    final topCount = allMatches.length < limit ? allMatches.length : limit;
    final results = <QuranSearchResult>[
      for (var i = 0; i < topCount; i++)
        _toResult(allMatches[i].ayah, allMatches[i].score, wordMatchers),
    ];

    return QuranSearchResponse(
      results: results,
      totalCount: allMatches.length,
      surahCounts: surahCounts,
    );
  }

  QuranSearchResult _toResult(
    _IndexedAyah ayah,
    int score,
    List<RegExp> wordMatchers,
  ) {
    final uthmaniWords = ayah.uthmaniText
        .split(' ')
        .where((w) => w.isNotEmpty)
        .toList();

    final ranges = <WordIndexRange>[];
    for (var i = 0; i < uthmaniWords.length; i++) {
      final key = normalizeArabic(
        uthmaniWords[i],
      ).toLowerCase().replaceAll(RegExp(r'وه$'), 'ه');
      if (key.isEmpty) continue;
      if (wordMatchers.any((re) => re.hasMatch(key))) {
        ranges.add(WordIndexRange(i, i));
      }
    }

    return QuranSearchResult(
      surah: ayah.surah,
      verse: ayah.verse,
      page: ayah.page,
      score: score,
      matchedWordRanges: ranges,
    );
  }
}
