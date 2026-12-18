import 'package:flutter/foundation.dart';

import '../../../core/quran/qcf_text_helper.dart';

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
