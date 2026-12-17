import '../../../core/database/app_database.dart';
import '../../../core/quran/quran_metadata.dart';
import '../models/analytics_summary.dart';
import '../models/memorization_observation.dart';

/// Indexed SQLite aggregation queries for memorization analytics.
class AnalyticsRepository {
  final AppDatabase Function() _dbProvider;

  const AnalyticsRepository([AppDatabase Function()? dbProvider])
      : _dbProvider = dbProvider ?? _defaultDb;

  static AppDatabase _defaultDb() => AppDatabase.instance;

  static const AnalyticsRepository instance = AnalyticsRepository();

  Future<AnalyticsSummary> loadSummary({
    ObservationType? filterType,
    bool activeOnly = false,
  }) async {
    final db = await _dbProvider().database;
    final conditions = <String>[];
    final args = <Object?>[];
    if (filterType != null) {
      conditions.add('category = ?');
      args.add(filterType.key);
    }
    if (activeOnly) {
      conditions.add('is_mastered = 0');
    }
    final where =
        conditions.isNotEmpty ? 'WHERE ${conditions.join(' AND ')}' : '';

    // 1. Overall type breakdown (respects activeOnly when enabled).
    final typeWhere = activeOnly ? 'WHERE is_mastered = 0' : '';
    final typeRows = await db.rawQuery(
      'SELECT category, COUNT(*) AS cnt FROM ${AppDatabase.tableObservations} '
      '$typeWhere GROUP BY category',
    );
    final byType = <ObservationType, int>{};
    for (final row in typeRows) {
      final type = ObservationType.fromKey(row['category'] as String);
      byType[type] = (row['cnt'] as int?) ?? 0;
    }

    // 2. Totals for active filter (always includes masteredCount across filterType).
    final totalsConditions = <String>[
      if (filterType != null) 'category = ?',
    ];
    final totalsArgs = <Object?>[
      if (filterType != null) filterType.key,
    ];
    final totalsWhere = totalsConditions.isNotEmpty
        ? 'WHERE ${totalsConditions.join(' AND ')}'
        : '';
    final totalsRow = (await db.rawQuery(
      'SELECT COUNT(*) AS total, '
      'SUM(CASE WHEN is_mastered = 1 THEN 1 ELSE 0 END) AS mastered, '
      'COALESCE(SUM(repeat_count), 0) AS repeats, '
      'COUNT(DISTINCT page_number) AS pages, '
      'COUNT(DISTINCT start_global_ayah) AS ayahs '
      'FROM ${AppDatabase.tableObservations} $totalsWhere',
      totalsArgs,
    ))
        .first;
    final totalObservations = (totalsRow['total'] as int?) ?? 0;
    final masteredCount = (totalsRow['mastered'] as int?) ?? 0;
    final totalRepeats = (totalsRow['repeats'] as int?) ?? 0;
    final affectedPages = (totalsRow['pages'] as int?) ?? 0;
    final affectedAyahs = (totalsRow['ayahs'] as int?) ?? 0;

    // 3. Surah breakdown (uses idx_observations_surah).
    final surahRows = await db.rawQuery(
      'SELECT start_surah, category, COUNT(*) AS cnt '
      'FROM ${AppDatabase.tableObservations} $where '
      'GROUP BY start_surah, category',
      args,
    );
    final surahBuckets = _bucketByKey(surahRows, (r) => r['start_surah'] as int);
    final surahStats = surahBuckets.entries.map((e) {
      final meta = surahMetadata[e.key - 1];
      return SurahStat(
        surahId: e.key,
        ayahCount: meta.ayahCount,
        totalCount: e.value.values.fold(0, (a, b) => a + b),
        byType: e.value,
      );
    }).toList()
      ..sort((a, b) => b.totalCount.compareTo(a.totalCount));

    // 4. Weakest Mushaf pages (uses idx_observations_page).
    final pageRows = await db.rawQuery(
      'SELECT page_number, category, COUNT(*) AS cnt '
      'FROM ${AppDatabase.tableObservations} $where '
      'GROUP BY page_number, category',
      args,
    );
    final pageBuckets = _bucketByKey(pageRows, (r) => r['page_number'] as int);
    final weakestPages = pageBuckets.entries.map((e) {
      return PageStat(
        pageNumber: e.key,
        totalCount: e.value.values.fold(0, (a, b) => a + b),
        byType: e.value,
      );
    }).toList()
      ..sort((a, b) => b.totalCount.compareTo(a.totalCount));

    // 5. Juz breakdown (uses idx_observations_global_ayah + binary search).
    final juzRows = await db.rawQuery(
      'SELECT start_global_ayah, category, COUNT(*) AS cnt '
      'FROM ${AppDatabase.tableObservations} $where '
      'GROUP BY start_global_ayah, category',
      args,
    );
    final juzBuckets = _bucketByKey(
      juzRows,
      (r) => juzForGlobalAyah(r['start_global_ayah'] as int),
    );
    final juzStats = juzBuckets.entries.map((e) {
      final meta = juzMetadata[e.key - 1];
      return JuzStat(
        juzId: e.key,
        nameAr: meta.nameAr,
        startPage: meta.startPage,
        totalCount: e.value.values.fold(0, (a, b) => a + b),
        byType: e.value,
      );
    }).toList()
      ..sort((a, b) => b.totalCount.compareTo(a.totalCount));

    // 6. Most repeated active spots (repeat_count >= 2).
    final repeatConditions = <String>[
      'is_mastered = 0',
      'repeat_count >= 2',
      if (filterType != null) 'category = ?',
    ];
    final repeatArgs = <Object?>[
      if (filterType != null) filterType.key,
    ];
    final repeatRows = await db.query(
      AppDatabase.tableObservations,
      where: repeatConditions.join(' AND '),
      whereArgs: repeatArgs,
      orderBy: 'repeat_count DESC, id DESC',
      limit: 5,
    );
    final mostRepeated = repeatRows.map(MemorizationObservation.fromMap).toList();

    return AnalyticsSummary(
      totalObservations: totalObservations,
      masteredCount: masteredCount,
      totalRepeats: totalRepeats,
      affectedAyahs: affectedAyahs,
      affectedPages: affectedPages,
      byType: byType,
      surahStats: surahStats,
      weakestPages: weakestPages.take(10).toList(),
      juzStats: juzStats,
      mostRepeated: mostRepeated,
    );
  }

  Future<List<MemorizationObservation>> getObservationsForSurah(
    int surahId, {
    ObservationType? filterType,
    bool activeOnly = false,
  }) async {
    final db = await _dbProvider().database;
    final conditions = <String>['start_surah = ?'];
    final args = <Object?>[surahId];
    if (filterType != null) {
      conditions.add('category = ?');
      args.add(filterType.key);
    }
    if (activeOnly) {
      conditions.add('is_mastered = 0');
    }
    final rows = await db.query(
      AppDatabase.tableObservations,
      where: conditions.join(' AND '),
      whereArgs: args,
      orderBy: 'repeat_count DESC, start_verse ASC, start_word ASC',
    );
    return rows.map(MemorizationObservation.fromMap).toList();
  }

  Map<int, TypeCountMap> _bucketByKey(
    List<Map<String, Object?>> rows,
    int Function(Map<String, Object?> row) keyOf,
  ) {
    final buckets = <int, TypeCountMap>{};
    for (final row in rows) {
      final key = keyOf(row);
      final type = ObservationType.fromKey(row['category'] as String);
      final cnt = (row['cnt'] as int?) ?? 0;
      final bucket = buckets.putIfAbsent(key, () => {});
      bucket[type] = (bucket[type] ?? 0) + cnt;
    }
    return buckets;
  }
}
