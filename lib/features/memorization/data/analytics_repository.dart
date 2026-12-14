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

  Future<AnalyticsSummary> loadSummary({ObservationType? filterType}) async {
    final db = await _dbProvider().database;
    final where = filterType != null ? 'WHERE category = ?' : '';
    final args = filterType != null ? [filterType.key] : <Object?>[];

    // 1. Overall type breakdown (always across all types for the stacked bar).
    final typeRows = await db.rawQuery(
      'SELECT category, COUNT(*) AS cnt FROM ${AppDatabase.tableObservations} '
      'GROUP BY category',
    );
    final byType = <ObservationType, int>{};
    for (final row in typeRows) {
      final type = ObservationType.fromKey(row['category'] as String);
      byType[type] = (row['cnt'] as int?) ?? 0;
    }

    // 2. Totals for active filter.
    final totalsRow = (await db.rawQuery(
      'SELECT COUNT(*) AS total, '
      'COUNT(DISTINCT page_number) AS pages, '
      'COUNT(DISTINCT start_global_ayah) AS ayahs '
      'FROM ${AppDatabase.tableObservations} $where',
      args,
    ))
        .first;
    final totalObservations = (totalsRow['total'] as int?) ?? 0;
    final affectedPages = (totalsRow['pages'] as int?) ?? 0;
    final affectedAyahs = (totalsRow['ayahs'] as int?) ?? 0;

    // 3. Surah breakdown (uses idx_observations_surah).
    final surahRows = await db.rawQuery(
      'SELECT start_surah, category, COUNT(*) AS cnt '
      'FROM ${AppDatabase.tableObservations} $where '
      'GROUP BY start_surah, category',
      args,
    );
    final surahBuckets = <int, TypeCountMap>{};
    for (final row in surahRows) {
      final surahId = row['start_surah'] as int;
      final type = ObservationType.fromKey(row['category'] as String);
      final cnt = (row['cnt'] as int?) ?? 0;
      final bucket = surahBuckets.putIfAbsent(surahId, () => {});
      bucket[type] = (bucket[type] ?? 0) + cnt;
    }
    final surahStats = surahBuckets.entries.map((e) {
      final meta = surahMetadata[e.key - 1];
      final total = e.value.values.fold(0, (a, b) => a + b);
      return SurahStat(
        surahId: e.key,
        ayahCount: meta.ayahCount,
        totalCount: total,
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
    final pageBuckets = <int, TypeCountMap>{};
    for (final row in pageRows) {
      final page = row['page_number'] as int;
      final type = ObservationType.fromKey(row['category'] as String);
      final cnt = (row['cnt'] as int?) ?? 0;
      final bucket = pageBuckets.putIfAbsent(page, () => {});
      bucket[type] = (bucket[type] ?? 0) + cnt;
    }
    final weakestPages = pageBuckets.entries.map((e) {
      final total = e.value.values.fold(0, (a, b) => a + b);
      return PageStat(pageNumber: e.key, totalCount: total, byType: e.value);
    }).toList()
      ..sort((a, b) => b.totalCount.compareTo(a.totalCount));

    // 5. Juz breakdown (uses idx_observations_global_ayah + binary search).
    final juzRows = await db.rawQuery(
      'SELECT start_global_ayah, category, COUNT(*) AS cnt '
      'FROM ${AppDatabase.tableObservations} $where '
      'GROUP BY start_global_ayah, category',
      args,
    );
    final juzBuckets = <int, TypeCountMap>{};
    for (final row in juzRows) {
      final juzId = juzForGlobalAyah(row['start_global_ayah'] as int);
      final type = ObservationType.fromKey(row['category'] as String);
      final cnt = (row['cnt'] as int?) ?? 0;
      final bucket = juzBuckets.putIfAbsent(juzId, () => {});
      bucket[type] = (bucket[type] ?? 0) + cnt;
    }
    final juzStats = juzBuckets.entries.map((e) {
      final meta = juzMetadata[e.key - 1];
      final total = e.value.values.fold(0, (a, b) => a + b);
      return JuzStat(
        juzId: e.key,
        nameAr: meta.nameAr,
        startPage: meta.startPage,
        totalCount: total,
        byType: e.value,
      );
    }).toList()
      ..sort((a, b) => b.totalCount.compareTo(a.totalCount));

    return AnalyticsSummary(
      totalObservations: totalObservations,
      affectedAyahs: affectedAyahs,
      affectedPages: affectedPages,
      byType: byType,
      surahStats: surahStats,
      weakestPages: weakestPages.take(10).toList(),
      juzStats: juzStats,
    );
  }

  Future<List<MemorizationObservation>> getObservationsForSurah(
    int surahId, {
    ObservationType? filterType,
  }) async {
    final db = await _dbProvider().database;
    final where = filterType != null
        ? 'start_surah = ? AND category = ?'
        : 'start_surah = ?';
    final args = filterType != null
        ? <Object?>[surahId, filterType.key]
        : <Object?>[surahId];
    final rows = await db.query(
      AppDatabase.tableObservations,
      where: where,
      whereArgs: args,
      orderBy: 'start_verse ASC, start_word ASC',
    );
    return rows.map(MemorizationObservation.fromMap).toList();
  }
}
