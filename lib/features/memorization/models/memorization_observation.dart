import 'package:flutter/foundation.dart';

import '../../../core/quran/quran_metadata.dart';
import 'observation_type.dart';

export 'observation_type.dart';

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

/// A recorded memorization observation (mistake, hesitation, tajweed,
/// mutashabihat, or note) spanning [start]..[end] (inclusive), visualized on the
/// Mushaf.
@immutable
class MemorizationObservation {
  final int? id;
  final int? sessionId;
  final int pageNumber;
  final WordPosition start;
  final WordPosition end;
  final int startGlobalAyah;
  final int endGlobalAyah;
  final ObservationType type;
  final String? note;
  final DateTime createdAt;

  const MemorizationObservation({
    this.id,
    this.sessionId,
    required this.pageNumber,
    required this.start,
    required this.end,
    required this.startGlobalAyah,
    required this.endGlobalAyah,
    required this.type,
    this.note,
    required this.createdAt,
  });

  /// Creates an observation with [start] <= [end], swapping if needed, and
  /// computes [startGlobalAyah] / [endGlobalAyah] automatically.
  factory MemorizationObservation.normalized({
    int? id,
    int? sessionId,
    required int pageNumber,
    required WordPosition a,
    required WordPosition b,
    required ObservationType type,
    String? note,
    DateTime? createdAt,
  }) {
    final ordered = a <= b ? (a, b) : (b, a);
    return MemorizationObservation(
      id: id,
      sessionId: sessionId,
      pageNumber: pageNumber,
      start: ordered.$1,
      end: ordered.$2,
      startGlobalAyah: globalAyahId(ordered.$1.surah, ordered.$1.verse),
      endGlobalAyah: globalAyahId(ordered.$2.surah, ordered.$2.verse),
      type: type,
      note: note,
      createdAt: createdAt ?? DateTime.now(),
    );
  }

  bool contains(WordPosition pos) => pos >= start && pos <= end;

  MemorizationObservation copyWith({
    int? id,
    int? sessionId,
    int? pageNumber,
    WordPosition? start,
    WordPosition? end,
    int? startGlobalAyah,
    int? endGlobalAyah,
    ObservationType? type,
    String? note,
    bool clearNote = false,
    DateTime? createdAt,
  }) {
    return MemorizationObservation(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      pageNumber: pageNumber ?? this.pageNumber,
      start: start ?? this.start,
      end: end ?? this.end,
      startGlobalAyah: startGlobalAyah ?? this.startGlobalAyah,
      endGlobalAyah: endGlobalAyah ?? this.endGlobalAyah,
      type: type ?? this.type,
      note: clearNote ? null : (note ?? this.note),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'session_id': sessionId,
        'page_number': pageNumber,
        'start_surah': start.surah,
        'start_verse': start.verse,
        'start_word': start.wordIndex,
        'end_surah': end.surah,
        'end_verse': end.verse,
        'end_word': end.wordIndex,
        'start_global_ayah': startGlobalAyah,
        'end_global_ayah': endGlobalAyah,
        'category': type.key,
        'note': note,
        'created_at': createdAt.toIso8601String(),
      };

  factory MemorizationObservation.fromMap(Map<String, Object?> map) {
    final startSurah = map['start_surah'] as int;
    final startVerse = map['start_verse'] as int;
    final endSurah = map['end_surah'] as int;
    final endVerse = map['end_verse'] as int;
    return MemorizationObservation(
      id: map['id'] as int?,
      sessionId: map['session_id'] as int?,
      pageNumber: map['page_number'] as int,
      start: WordPosition(
        surah: startSurah,
        verse: startVerse,
        wordIndex: map['start_word'] as int,
      ),
      end: WordPosition(
        surah: endSurah,
        verse: endVerse,
        wordIndex: map['end_word'] as int,
      ),
      startGlobalAyah:
          (map['start_global_ayah'] as int?) ??
          globalAyahId(startSurah, startVerse),
      endGlobalAyah:
          (map['end_global_ayah'] as int?) ?? globalAyahId(endSurah, endVerse),
      type: ObservationType.fromKey(map['category'] as String),
      note: map['note'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
