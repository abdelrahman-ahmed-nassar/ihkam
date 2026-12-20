import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/quran_metadata.dart';

/// A single detailed thematic category within a [TopicFamilyInfo].
@immutable
class TopicCategoryInfo {
  final String category;
  final Color categoryColor;
  final Color categoryColorDark;

  const TopicCategoryInfo({
    required this.category,
    required this.categoryColor,
    required this.categoryColorDark,
  });

  Color colorFor({required bool isDark}) =>
      isDark ? categoryColorDark : categoryColor;
}

/// Top-level thematic family grouping multiple [TopicCategoryInfo] entries.
@immutable
class TopicFamilyInfo {
  final String family;
  final List<TopicCategoryInfo> categories;

  const TopicFamilyInfo({
    required this.family,
    required this.categories,
  });
}

/// A single topical passage from "التقسيم الموضوعي لآيات القرآن الكريم".
@immutable
class QuranTopicEntry {
  final String id;
  final int surah;
  final int from;
  final int to;
  final List<int>? ayahs;
  final String topic;
  final String family;
  final String category;
  final Color categoryColor;
  final Color categoryColorDark;
  final List<int>? parentRange;

  const QuranTopicEntry({
    required this.id,
    required this.surah,
    required this.from,
    required this.to,
    this.ayahs,
    required this.topic,
    required this.family,
    required this.category,
    required this.categoryColor,
    required this.categoryColorDark,
    this.parentRange,
  });

  Color colorFor({required bool isDark}) =>
      isDark ? categoryColorDark : categoryColor;

  int get firstAyah => (ayahs != null && ayahs!.isNotEmpty) ? ayahs!.first : from;

  bool get isSubTopic => parentRange != null;

  /// Human-readable Arabic verse range label (e.g. `الآيات ١–٤` or `الآية ٥`).
  String get verseRangeLabelAr {
    final list = ayahs;
    if (list != null && list.isNotEmpty) {
      if (list.length == 1) {
        return 'الآية ${convertToArabicNumber('${list.first}')}';
      }
      final joined = list.map((a) => convertToArabicNumber('$a')).join('، ');
      return 'الآيات $joined';
    }
    if (from == to) {
      return 'الآية ${convertToArabicNumber('$from')}';
    }
    return 'الآيات ${convertToArabicNumber('$from')}–${convertToArabicNumber('$to')}';
  }
}

class _TopicsIndex {
  final List<TopicFamilyInfo> families;
  final List<QuranTopicEntry?> byGlobalAyah;

  const _TopicsIndex({
    required this.families,
    required this.byGlobalAyah,
  });
}

Color _parseHexColor(String? hex, Color fallback) {
  if (hex == null || hex.isEmpty) return fallback;
  final cleaned = hex.startsWith('#') ? hex.substring(1) : hex;
  if (cleaned.length != 6) return fallback;
  final value = int.tryParse(cleaned, radix: 16);
  if (value == null) return fallback;
  return Color(0xFF000000 | value);
}

_TopicsIndex _buildTopicsIndex(Map<String, dynamic> decoded) {
  final families = <TopicFamilyInfo>[];
  final rawFamilies = decoded['families'];
  if (rawFamilies is List) {
    for (final rawFam in rawFamilies) {
      if (rawFam is! Map<String, dynamic>) continue;
      final familyName = rawFam['family'] as String? ?? '';
      final categories = <TopicCategoryInfo>[];
      final rawCats = rawFam['categories'];
      if (rawCats is List) {
        for (final rawCat in rawCats) {
          if (rawCat is! Map<String, dynamic>) continue;
          final light = _parseHexColor(
            rawCat['category_color'] as String?,
            const Color(0xFFC8C8C8),
          );
          final dark = _parseHexColor(
            rawCat['category_color_dark'] as String?,
            const Color(0xFF3C3C3C),
          );
          categories.add(
            TopicCategoryInfo(
              category: rawCat['category'] as String? ?? '',
              categoryColor: light,
              categoryColorDark: dark,
            ),
          );
        }
      }
      families.add(
        TopicFamilyInfo(
          family: familyName,
          categories: List<TopicCategoryInfo>.unmodifiable(categories),
        ),
      );
    }
  }

  final byGlobalAyah = List<QuranTopicEntry?>.filled(6237, null);
  final subTopics = <QuranTopicEntry>[];

  void assignEntry(QuranTopicEntry entry) {
    final surahIdx = entry.surah - 1;
    if (surahIdx < 0 || surahIdx >= surahMetadata.length) return;
    final maxAyah = surahMetadata[surahIdx].ayahCount;
    final verses = entry.ayahs ??
        [for (var a = entry.from; a <= entry.to; a++) a];
    for (final a in verses) {
      if (a < 1 || a > maxAyah) continue;
      byGlobalAyah[globalAyahId(entry.surah, a)] = entry;
    }
  }

  final rawSurahs = decoded['surahs'];
  if (rawSurahs is List) {
    for (final rawSurah in rawSurahs) {
      if (rawSurah is! Map<String, dynamic>) continue;
      final surahNum = (rawSurah['number'] as num?)?.toInt();
      if (surahNum == null) continue;
      final rawTopics = rawSurah['topics'];
      if (rawTopics is! List) continue;
      for (final rawTopic in rawTopics) {
        if (rawTopic is! Map<String, dynamic>) continue;
        final from = (rawTopic['from'] as num?)?.toInt() ?? 1;
        final to = (rawTopic['to'] as num?)?.toInt() ?? from;
        final rawAyahs = rawTopic['ayahs'];
        List<int>? ayahs;
        if (rawAyahs is List) {
          ayahs = List<int>.unmodifiable(
            rawAyahs.whereType<num>().map((n) => n.toInt()),
          );
        }
        final light = _parseHexColor(
          rawTopic['category_color'] as String?,
          const Color(0xFFC8C8C8),
        );
        final dark = _parseHexColor(
          rawTopic['category_color_dark'] as String?,
          const Color(0xFF3C3C3C),
        );
        final rawParentRange = rawTopic['parent_range'];
        List<int>? parentRange;
        if (rawParentRange is List) {
          parentRange = List<int>.unmodifiable(
            rawParentRange.whereType<num>().map((n) => n.toInt()),
          );
        }
        final entry = QuranTopicEntry(
          id: rawTopic['id'] as String? ?? '$surahNum:$from-$to',
          surah: surahNum,
          from: from,
          to: to,
          ayahs: ayahs,
          topic: rawTopic['topic'] as String? ?? '',
          family: rawTopic['family'] as String? ?? '',
          category: rawTopic['category'] as String? ?? '',
          categoryColor: light,
          categoryColorDark: dark,
          parentRange: parentRange,
        );
        if (entry.parentRange != null) {
          subTopics.add(entry);
        } else {
          assignEntry(entry);
        }
      }
    }
  }

  // Apply nested sub-topics after parent ranges so sub-topics take precedence.
  for (final sub in subTopics) {
    assignEntry(sub);
  }

  return _TopicsIndex(
    families: List<TopicFamilyInfo>.unmodifiable(families),
    byGlobalAyah: byGlobalAyah,
  );
}

Map<String, dynamic> _decodeTopicsJson(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is Map<String, dynamic>) {
    return decoded;
  }
  return const {};
}

/// Offline repository backed by `assets/topical-division/topics.json`.
class TopicsRepository {
  static const assetPath = 'assets/topical-division/topics.json';
  static const sourceTitleAr =
      'التفسير الموضوعي للحافظ المتقن مع أسباب النزول وشرح المفردات';
  static const Color swatchColor = Color(0xFF3F7CAC);

  _TopicsIndex? _index;
  Future<void>? _loadingFuture;
  String? _lastError;
  final Map<int, List<QuranTopicEntry>> _pageTopicsCache = {};

  TopicsRepository._();

  static final TopicsRepository instance = TopicsRepository._();

  /// Creates a repository backed by an in-memory JSON string (for tests).
  TopicsRepository.withJsonString(String rawJson)
      : _index = _buildTopicsIndex(_decodeTopicsJson(rawJson));

  bool get isLoaded => _index != null;

  String? get lastError => _lastError;

  List<TopicFamilyInfo> get families => _index?.families ?? const [];

  Future<void> ensureLoaded() {
    if (_index != null) return Future.value();
    return _loadingFuture ??= _loadAsset();
  }

  Future<void> _loadAsset() async {
    try {
      _lastError = null;
      final raw = await rootBundle.loadString(assetPath);
      final decoded = await compute(_decodeTopicsJson, raw);
      _index = _buildTopicsIndex(decoded);
    } catch (e, st) {
      _lastError = e.toString();
      debugPrint('TopicsRepository failed to load $assetPath: $e\n$st');
    } finally {
      _loadingFuture = null;
    }
  }

  /// Synchronous O(1) lookup of the topic covering `(surah, verse)`, or `null`
  /// if [ensureLoaded] has not completed yet or indices are out of bounds.
  QuranTopicEntry? topicForAyahSync(int surah, int verse) {
    final idx = _index;
    if (idx == null) return null;
    if (surah < 1 || surah > surahMetadata.length) return null;
    final maxAyah = surahMetadata[surah - 1].ayahCount;
    if (verse < 1 || verse > maxAyah) return null;
    return idx.byGlobalAyah[globalAyahId(surah, verse)];
  }

  /// Returns the distinct topics appearing on Mushaf [pageNumber] in reading order.
  Future<List<QuranTopicEntry>> getTopicsForPage(int pageNumber) async {
    await ensureLoaded();
    return topicsForPageSync(pageNumber);
  }

  /// Synchronous lookup of topics appearing on [pageNumber] (returns empty list
  /// if [ensureLoaded] has not completed yet).
  List<QuranTopicEntry> topicsForPageSync(int pageNumber) {
    final idx = _index;
    if (idx == null || pageNumber < 1 || pageNumber > totalPagesCount) {
      return const [];
    }
    final cached = _pageTopicsCache[pageNumber];
    if (cached != null) return cached;

    final ranges = getPageData(pageNumber);
    final seenIds = <String>{};
    final result = <QuranTopicEntry>[];

    for (final r in ranges) {
      final surah = int.parse(r['surah'].toString());
      final start = int.parse(r['start'].toString());
      final end = int.parse(r['end'].toString());
      for (var v = start; v <= end; v++) {
        final entry = topicForAyahSync(surah, v);
        if (entry != null && seenIds.add(entry.id)) {
          result.add(entry);
        }
      }
    }

    final frozen = List<QuranTopicEntry>.unmodifiable(result);
    _pageTopicsCache[pageNumber] = frozen;
    return frozen;
  }
}
