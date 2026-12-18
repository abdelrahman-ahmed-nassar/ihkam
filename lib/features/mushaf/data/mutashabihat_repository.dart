import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/qcf_text_helper.dart';
import '../../../core/utils/arabic_search.dart';
import '../models/mutashabihat_models.dart';

export '../models/mutashabihat_models.dart';

/// Offline repository for QUL Mutashabihat ul Quran (`phrases.json`,
/// `phrase_verses.json`, and `similar_ayahs.json`).
class MutashabihatRepository {
  static const phrasesAssetPath = 'assets/mutashabihat/phrases.json';
  static const phraseVersesAssetPath = 'assets/mutashabihat/phrase_verses.json';
  static const similarAyahsAssetPath = 'assets/mutashabihat/similar_ayahs.json';

  Map<String, dynamic>? _phrases;
  Map<String, dynamic>? _phraseVerses;
  Map<String, dynamic>? _similarAyahs;
  List<MutashabihatGlobalPhrase>? _cachedAllPhrases;
  List<SimilarAyahGlobalGroup>? _cachedAllSimilarGroups;
  Future<void>? _loadingFuture;

  MutashabihatRepository._();

  static final MutashabihatRepository instance = MutashabihatRepository._();

  /// Creates a repository backed by in-memory JSON maps (for tests).
  MutashabihatRepository.withMaps({
    required Map<String, dynamic> phrases,
    required Map<String, dynamic> phraseVerses,
    Map<String, dynamic>? similarAyahs,
  })  : _phrases = phrases,
        _phraseVerses = phraseVerses,
        _similarAyahs = similarAyahs ?? const {};

  Future<void> _ensureLoaded() {
    if (_phrases != null && _phraseVerses != null && _similarAyahs != null) {
      return Future.value();
    }
    return _loadingFuture ??= _loadAssets();
  }

  Future<void> _loadAssets() async {
    try {
      final results = await Future.wait([
        rootBundle.loadString(phrasesAssetPath),
        rootBundle.loadString(phraseVersesAssetPath),
        rootBundle.loadString(similarAyahsAssetPath).catchError((_) => '{}'),
      ]);
      _phrases = jsonDecode(results[0]) as Map<String, dynamic>;
      _phraseVerses = jsonDecode(results[1]) as Map<String, dynamic>;
      _similarAyahs = jsonDecode(results[2]) as Map<String, dynamic>;
    } catch (_) {
      // Assets not bundled yet; fail gracefully with empty data.
      _phrases = const {};
      _phraseVerses = const {};
      _similarAyahs = const {};
    } finally {
      _loadingFuture = null;
    }
  }

  /// Returns all Mutashabihat phrases occurring in `(surah, verse)`, excluding
  /// `(surah, verse)` itself from each phrase's [MutashabihatPhrase.matches].
  Future<List<MutashabihatPhrase>> getForAyah(int surah, int verse) async {
    await _ensureLoaded();
    final phrases = _phrases;
    final phraseVerses = _phraseVerses;
    if (phrases == null || phraseVerses == null) return const [];

    final currentKey = '$surah:$verse';
    final rawIds = phraseVerses[currentKey];
    if (rawIds is! List || rawIds.isEmpty) return const [];

    final result = <MutashabihatPhrase>[];
    for (final rawId in rawIds) {
      final id = rawId.toString();
      final entry = phrases[id];
      if (entry is! Map<String, dynamic>) continue;

      final ayahMap = entry['ayah'];
      if (ayahMap is! Map<String, dynamic>) continue;

      final currentRanges = _parseRanges(ayahMap[currentKey]);
      final extracted = _extractMatches(ayahMap, excludeKey: currentKey);
      if (extracted.matches.isEmpty) continue;

      result.add(
        MutashabihatPhrase(
          id: id,
          surahCount: (entry['surahs'] as num?)?.toInt() ?? 0,
          ayahCount: (entry['ayahs'] as num?)?.toInt() ?? 0,
          totalCount: (entry['count'] as num?)?.toInt() ?? 0,
          currentAyahRanges: currentRanges,
          matches: extracted.matches,
        ),
      );
    }

    result.sort((a, b) {
      final aStart =
          a.currentAyahRanges.isEmpty ? 0 : a.currentAyahRanges.first.start;
      final bStart =
          b.currentAyahRanges.isEmpty ? 0 : b.currentAyahRanges.first.start;
      return aStart.compareTo(bStart);
    });
    return result;
  }

  /// Returns near-similar and Huffaz-confusable ayahs for `(surah, verse)`
  /// from `similar_ayahs.json`.
  Future<List<SimilarAyahMatch>> getSimilarAyahs(int surah, int verse) async {
    await _ensureLoaded();
    final similarAyahs = _similarAyahs;
    if (similarAyahs == null) return const [];
    return _parseSimilarMatches(similarAyahs['$surah:$verse']);
  }

  /// Returns all near-similar / Huffaz-confusable ayah groups from
  /// `similar_ayahs.json`, sorted in Mushaf order.
  Future<List<SimilarAyahGlobalGroup>> getAllSimilarAyahs() async {
    if (_cachedAllSimilarGroups != null) return _cachedAllSimilarGroups!;
    await _ensureLoaded();
    final similarAyahs = _similarAyahs;
    if (similarAyahs == null || similarAyahs.isEmpty) return const [];

    final result = <SimilarAyahGlobalGroup>[];
    for (final entry in similarAyahs.entries) {
      final key = _parseAyahKey(entry.key);
      if (key == null) continue;

      final matches = _parseSimilarMatches(entry.value);
      if (matches.isEmpty) continue;

      final surahIds = <int>{key.surah, for (final m in matches) m.surah};
      final text = getVerse(key.surah, key.verse, verseEndSymbol: false);
      result.add(
        SimilarAyahGlobalGroup(
          surah: key.surah,
          verse: key.verse,
          matches: matches,
          surahIds: surahIds,
          normalizedSearchText: normalizeArabicForSearch(text),
        ),
      );
    }

    result.sort((a, b) {
      final sCmp = a.surah.compareTo(b.surah);
      return sCmp != 0 ? sCmp : a.verse.compareTo(b.verse);
    });
    return _cachedAllSimilarGroups = List.unmodifiable(result);
  }

  /// Returns all shared Mutashabihat phrases from `phrases.json`, sorted by
  /// source ayah order.
  Future<List<MutashabihatGlobalPhrase>> getAll() async {
    if (_cachedAllPhrases != null) return _cachedAllPhrases!;
    await _ensureLoaded();
    final phrases = _phrases;
    if (phrases == null || phrases.isEmpty) return const [];

    final result = <MutashabihatGlobalPhrase>[];
    for (final entryItem in phrases.entries) {
      final entry = entryItem.value;
      if (entry is! Map<String, dynamic>) continue;

      final ayahMap = entry['ayah'];
      if (ayahMap is! Map<String, dynamic> || ayahMap.isEmpty) continue;

      final extracted = _extractMatches(ayahMap);
      if (extracted.matches.isEmpty) continue;

      final source = _resolveSource(
        entry['source'],
        fallbackMatch: extracted.matches.first,
      );
      final searchText = _extractPhraseSearchText(
        source.surah,
        source.verse,
        source.ranges.first,
      );

      result.add(
        MutashabihatGlobalPhrase(
          id: entryItem.key,
          sourceSurah: source.surah,
          sourceVerse: source.verse,
          sourceRanges: source.ranges,
          surahCount:
              (entry['surahs'] as num?)?.toInt() ?? extracted.surahIds.length,
          ayahCount:
              (entry['ayahs'] as num?)?.toInt() ?? extracted.matches.length,
          totalCount:
              (entry['count'] as num?)?.toInt() ?? extracted.matches.length,
          matches: extracted.matches,
          surahIds: extracted.surahIds,
          normalizedSearchText: normalizeArabicForSearch(searchText),
        ),
      );
    }

    result.sort((a, b) {
      final sCmp = a.sourceSurah.compareTo(b.sourceSurah);
      if (sCmp != 0) return sCmp;
      final vCmp = a.sourceVerse.compareTo(b.sourceVerse);
      if (vCmp != 0) return vCmp;
      return a.sourceRanges.first.start.compareTo(b.sourceRanges.first.start);
    });
    return _cachedAllPhrases = List.unmodifiable(result);
  }

  static ({int surah, int verse})? _parseAyahKey(String rawKey) {
    final parts = rawKey.split(':');
    if (parts.length != 2) return null;
    final surah = int.tryParse(parts[0]);
    final verse = int.tryParse(parts[1]);
    if (surah == null || verse == null) return null;
    return (surah: surah, verse: verse);
  }

  static ({List<MutashabihatMatch> matches, Set<int> surahIds}) _extractMatches(
    Map<String, dynamic> ayahMap, {
    String? excludeKey,
  }) {
    final matches = <MutashabihatMatch>[];
    final surahIds = <int>{};
    for (final item in ayahMap.entries) {
      if (excludeKey != null && item.key == excludeKey) continue;
      final key = _parseAyahKey(item.key);
      if (key == null) continue;
      final ranges = _parseRanges(item.value);
      if (ranges.isEmpty) continue;
      surahIds.add(key.surah);
      matches.add(
        MutashabihatMatch(surah: key.surah, verse: key.verse, ranges: ranges),
      );
    }
    matches.sort((a, b) {
      final sCmp = a.surah.compareTo(b.surah);
      return sCmp != 0 ? sCmp : a.verse.compareTo(b.verse);
    });
    return (matches: matches, surahIds: surahIds);
  }

  static ({int surah, int verse, List<WordIndexRange> ranges}) _resolveSource(
    Object? rawSource, {
    required MutashabihatMatch fallbackMatch,
  }) {
    if (rawSource is Map<String, dynamic>) {
      final key = _parseAyahKey(rawSource['key'] as String? ?? '');
      final from = (rawSource['from'] as num?)?.toInt();
      final to = (rawSource['to'] as num?)?.toInt();
      if (key != null && from != null && to != null) {
        return (
          surah: key.surah,
          verse: key.verse,
          ranges: [_toZeroBasedRange(from, to)],
        );
      }
    }
    return (
      surah: fallbackMatch.surah,
      verse: fallbackMatch.verse,
      ranges: fallbackMatch.ranges,
    );
  }

  static List<SimilarAyahMatch> _parseSimilarMatches(Object? rawList) {
    if (rawList is! List || rawList.isEmpty) return const [];
    final result = <SimilarAyahMatch>[];
    for (final item in rawList) {
      if (item is! Map<String, dynamic>) continue;
      final mSurah = (item['surah'] as num?)?.toInt();
      final mVerse = (item['verse'] as num?)?.toInt();
      if (mSurah == null || mVerse == null) continue;

      final rawSources = item['sources'];
      final sources = rawSources is List
          ? rawSources.map((e) => e.toString()).toList()
          : const <String>[];

      result.add(
        SimilarAyahMatch(
          surah: mSurah,
          verse: mVerse,
          endVerse: (item['endVerse'] as num?)?.toInt(),
          sources: sources,
          score: (item['score'] as num?)?.toInt(),
          coveragePct: (item['coveragePct'] as num?)?.toInt(),
          matchedRanges: _parseRanges(item['matchedRanges']),
          ctx: (item['ctx'] as num?)?.toInt(),
        ),
      );
    }
    return result;
  }

  static String _extractPhraseSearchText(
    int surah,
    int verse,
    WordIndexRange range,
  ) {
    final words = getVerse(surah, verse, verseEndSymbol: false)
        .split(' ')
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '';
    final start = range.start.clamp(0, words.length - 1);
    final end = range.end.clamp(start, words.length - 1);
    return words.sublist(start, end + 1).join(' ');
  }

  static WordIndexRange _toZeroBasedRange(int from, int to) {
    final start = (from - 1).clamp(0, 1 << 20);
    final end = (to - 1).clamp(start, 1 << 20);
    return WordIndexRange(start, end);
  }

  /// Converts QUL's 1-based `[from, to]` ranges to 0-based [WordIndexRange]s.
  static List<WordIndexRange> _parseRanges(Object? raw) {
    if (raw is! List) return const [];
    final ranges = <WordIndexRange>[];
    for (final item in raw) {
      if (item is! List || item.length < 2) continue;
      final from = (item[0] as num?)?.toInt();
      final to = (item[1] as num?)?.toInt();
      if (from == null || to == null) continue;
      ranges.add(_toZeroBasedRange(from, to));
    }
    return ranges;
  }
}
