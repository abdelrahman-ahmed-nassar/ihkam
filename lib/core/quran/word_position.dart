import 'package:flutter/foundation.dart';

/// Identifies a single word in the Quran by (surah, verse, 0-based wordIndex).
@immutable
class WordPosition implements Comparable<WordPosition> {
  final int surah;
  final int verse;
  final int wordIndex;

  const WordPosition({
    required this.surah,
    required this.verse,
    required this.wordIndex,
  });

  @override
  int compareTo(WordPosition other) {
    final surahCmp = surah.compareTo(other.surah);
    if (surahCmp != 0) return surahCmp;
    final verseCmp = verse.compareTo(other.verse);
    if (verseCmp != 0) return verseCmp;
    return wordIndex.compareTo(other.wordIndex);
  }

  bool operator <=(WordPosition other) => compareTo(other) <= 0;
  bool operator >=(WordPosition other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WordPosition &&
          surah == other.surah &&
          verse == other.verse &&
          wordIndex == other.wordIndex;

  @override
  int get hashCode => Object.hash(surah, verse, wordIndex);

  @override
  String toString() => 'WordPosition($surah:$verse:$wordIndex)';
}
