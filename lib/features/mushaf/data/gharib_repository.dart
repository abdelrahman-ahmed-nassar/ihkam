import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/quran/qcf_text_helper.dart';

/// A single uncommon Quranic word and its concise meaning.
@immutable
class GharibWordEntry {
  final String word;
  final String meaning;
  final int? startWord;
  final int? endWord;

  const GharibWordEntry({
    required this.word,
    required this.meaning,
    this.startWord,
    this.endWord,
  });
}

Map<String, dynamic> _decodeGharibJson(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is Map<String, dynamic>) {
    return decoded;
  }
  return const {};
}

/// Offline repository backed by the bundled word-level JSON of
/// "الميسر في غريب القرآن" (from QUL resource 519).
class GharibRepository {
  static const assetPath = 'assets/gharib/al-muyassar-fi-al-gharib.json';
  static const sourceTitleAr = 'الميسر في غريب القرآن';
  static const Color swatchColor = Color(0xFF00796B);

  Map<String, dynamic>? _data;
  Future<void>? _loadingFuture;

  GharibRepository._();

  static final GharibRepository instance = GharibRepository._();

  /// Creates a repository backed by an in-memory JSON map (for tests).
  GharibRepository.withMap(Map<String, dynamic> data) : _data = data;

  Future<void> _ensureLoaded() {
    if (_data != null) return Future.value();
    return _loadingFuture ??= _loadAsset();
  }

  Future<void> _loadAsset() async {
    try {
      final raw = await rootBundle.loadString(assetPath);
      _data = await compute(_decodeGharibJson, raw);
    } catch (_) {
      _data = const {};
    } finally {
      _loadingFuture = null;
    }
  }

  /// Returns all Gharib word-meaning pairs for `(surah, verse)`.
  Future<List<GharibWordEntry>> getForAyah(int surah, int verse) async {
    await _ensureLoaded();
    final data = _data;
    if (data == null || data.isEmpty) return const [];

    final rawList = data['$surah:$verse'];
    if (rawList is! List || rawList.isEmpty) return const [];

    final entries = <GharibWordEntry>[];
    for (final item in rawList) {
      if (item is! Map<String, dynamic>) continue;
      final word = (item['word'] as String? ?? '').trim();
      final meaning = (item['meaning'] as String? ?? '').trim();
      if (meaning.isEmpty) continue;
      final startWord = (item['startWord'] as num?)?.toInt();
      final endWord = (item['endWord'] as num?)?.toInt();
      entries.add(
        GharibWordEntry(
          word: word,
          meaning: meaning,
          startWord: startWord,
          endWord: endWord,
        ),
      );
    }
    return entries;
  }

  /// Returns 0-based Uthmani [WordIndexRange]s for all Gharib words in
  /// `(surah, verse)` that have resolved indices.
  Future<List<WordIndexRange>> getWordRangesForAyah(int surah, int verse) async {
    final entries = await getForAyah(surah, verse);
    if (entries.isEmpty) return const [];
    final ranges = <WordIndexRange>[];
    for (final entry in entries) {
      final start = entry.startWord;
      final end = entry.endWord;
      if (start != null && end != null) {
        ranges.add(WordIndexRange(start, end));
      }
    }
    return ranges;
  }
}
