import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/qcf_text_helper.dart';
import '../../../core/utils/arabic_search.dart';

/// A single ayah occurrence of a shared Mutashabihat phrase.
@immutable
class MutashabihatMatch {
  final int surah;
  final int verse;
  final List<WordIndexRange> ranges;

  const MutashabihatMatch({
    required this.surah,
    required this.verse,
    required this.ranges,
  });
}

/// A near-similar or Huffaz-confusable ayah entry from `similar_ayahs.json`.
@immutable
class SimilarAyahMatch {
  final int surah;
  final int verse;
  final int? endVerse;
  final List<String> sources;
  final int? score;
  final int? coveragePct;
  final List<WordIndexRange> matchedRanges;
  final int? ctx;

  const SimilarAyahMatch({
    required this.surah,
    required this.verse,
    this.endVerse,
    required this.sources,
    this.score,
    this.coveragePct,
    required this.matchedRanges,
    this.ctx,
  });

  bool get isHuffaz => sources.contains('huffaz');
}

/// A source ayah and all of its near-similar / Huffaz-confusable matches for
/// the global Mutashabihat index.
@immutable
class SimilarAyahGlobalGroup {
  final int surah;
  final int verse;
  final List<SimilarAyahMatch> matches;
  final Set<int> surahIds;
  final String normalizedSearchText;

  const SimilarAyahGlobalGroup({
    required this.surah,
    required this.verse,
    required this.matches,
    required this.surahIds,
    required this.normalizedSearchText,
  });

  bool get hasHuffaz => matches.any((m) => m.isHuffaz);
}

/// A shared Quranic phrase and all other ayahs where it appears.
@immutable
class MutashabihatPhrase {
  final String id;
  final int surahCount;
  final int ayahCount;
  final int totalCount;
  final List<WordIndexRange> currentAyahRanges;
  final List<MutashabihatMatch> matches;

  const MutashabihatPhrase({
    required this.id,
    required this.surahCount,
    required this.ayahCount,
    required this.totalCount,
    required this.currentAyahRanges,
    required this.matches,
  });
}

/// A shared Mutashabihat phrase entry for the global Mutashabihat index.
@immutable
class MutashabihatGlobalPhrase {
  final String id;
  final int sourceSurah;
  final int sourceVerse;
  final List<WordIndexRange> sourceRanges;
  final int surahCount;
  final int ayahCount;
  final int totalCount;
  final List<MutashabihatMatch> matches;
  final Set<int> surahIds;
  final String normalizedSearchText;

  const MutashabihatGlobalPhrase({
    required this.id,
    required this.sourceSurah,
    required this.sourceVerse,
    required this.sourceRanges,
    required this.surahCount,
    required this.ayahCount,
    required this.totalCount,
    required this.matches,
    required this.surahIds,
    required this.normalizedSearchText,
  });
}

/// Offline repository for QUL Mutashabihat ul Quran (`phrases.json` and
/// `phrase_verses.json`).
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
      final matches = <MutashabihatMatch>[];

      for (final item in ayahMap.entries) {
        if (item.key == currentKey) continue;
        final parts = item.key.split(':');
        if (parts.length != 2) continue;
        final mSurah = int.tryParse(parts[0]);
        final mVerse = int.tryParse(parts[1]);
        if (mSurah == null || mVerse == null) continue;

        final ranges = _parseRanges(item.value);
        if (ranges.isEmpty) continue;
        matches.add(
          MutashabihatMatch(surah: mSurah, verse: mVerse, ranges: ranges),
        );
      }

      if (matches.isEmpty) continue;
      matches.sort((a, b) {
        final sCmp = a.surah.compareTo(b.surah);
        return sCmp != 0 ? sCmp : a.verse.compareTo(b.verse);
      });

      result.add(
        MutashabihatPhrase(
          id: id,
          surahCount: (entry['surahs'] as num?)?.toInt() ?? 0,
          ayahCount: (entry['ayahs'] as num?)?.toInt() ?? 0,
          totalCount: (entry['count'] as num?)?.toInt() ?? 0,
          currentAyahRanges: currentRanges,
          matches: matches,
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
      final parts = entry.key.split(':');
      if (parts.length != 2) continue;
      final surah = int.tryParse(parts[0]);
      final verse = int.tryParse(parts[1]);
      if (surah == null || verse == null) continue;

      final matches = _parseSimilarMatches(entry.value);
      if (matches.isEmpty) continue;

      final surahIds = <int>{surah, for (final m in matches) m.surah};
      final text = getVerse(surah, verse, verseEndSymbol: false);
      result.add(
        SimilarAyahGlobalGroup(
          surah: surah,
          verse: verse,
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

      final matches = <MutashabihatMatch>[];
      final surahIds = <int>{};
      for (final item in ayahMap.entries) {
        final parts = item.key.split(':');
        if (parts.length != 2) continue;
        final mSurah = int.tryParse(parts[0]);
        final mVerse = int.tryParse(parts[1]);
        if (mSurah == null || mVerse == null) continue;

        final ranges = _parseRanges(item.value);
        if (ranges.isEmpty) continue;
        surahIds.add(mSurah);
        matches.add(
          MutashabihatMatch(surah: mSurah, verse: mVerse, ranges: ranges),
        );
      }
      if (matches.isEmpty) continue;

      matches.sort((a, b) {
        final sCmp = a.surah.compareTo(b.surah);
        return sCmp != 0 ? sCmp : a.verse.compareTo(b.verse);
      });

      final source = entry['source'];
      int sourceSurah = matches.first.surah;
      int sourceVerse = matches.first.verse;
      List<WordIndexRange> sourceRanges = matches.first.ranges;
      if (source is Map<String, dynamic>) {
        final keyParts = (source['key'] as String? ?? '').split(':');
        final from = (source['from'] as num?)?.toInt();
        final to = (source['to'] as num?)?.toInt();
        if (keyParts.length == 2 && from != null && to != null) {
          final s = int.tryParse(keyParts[0]);
          final v = int.tryParse(keyParts[1]);
          if (s != null && v != null) {
            sourceSurah = s;
            sourceVerse = v;
            sourceRanges = [
              WordIndexRange(
                (from - 1).clamp(0, 1 << 20),
                (to - 1).clamp((from - 1).clamp(0, 1 << 20), 1 << 20),
              ),
            ];
          }
        }
      }

      final searchText = _extractPhraseSearchText(
        sourceSurah,
        sourceVerse,
        sourceRanges.first,
      );

      result.add(
        MutashabihatGlobalPhrase(
          id: entryItem.key,
          sourceSurah: sourceSurah,
          sourceVerse: sourceVerse,
          sourceRanges: sourceRanges,
          surahCount: (entry['surahs'] as num?)?.toInt() ?? surahIds.length,
          ayahCount: (entry['ayahs'] as num?)?.toInt() ?? matches.length,
          totalCount: (entry['count'] as num?)?.toInt() ?? matches.length,
          matches: matches,
          surahIds: surahIds,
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

  /// Converts QUL's 1-based `[from, to]` ranges to 0-based [WordIndexRange]s.
  static List<WordIndexRange> _parseRanges(Object? raw) {
    if (raw is! List) return const [];
    final ranges = <WordIndexRange>[];
    for (final item in raw) {
      if (item is! List || item.length < 2) continue;
      final from = (item[0] as num?)?.toInt();
      final to = (item[1] as num?)?.toInt();
      if (from == null || to == null) continue;
      final start = (from - 1).clamp(0, 1 << 20);
      final end = (to - 1).clamp(start, 1 << 20);
      ranges.add(WordIndexRange(start, end));
    }
    return ranges;
  }
}
