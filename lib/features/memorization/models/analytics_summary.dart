import 'memorization_observation.dart';

/// Per-category counts shared by overview, surah, page, and juz stats.
typedef TypeCountMap = Map<ObservationType, int>;

class SurahStat {
  final int surahId;
  final int ayahCount;
  final int totalCount;
  final TypeCountMap byType;

  const SurahStat({
    required this.surahId,
    required this.ayahCount,
    required this.totalCount,
    required this.byType,
  });

  /// Observations per ayah (used for weakest-by-density ranking).
  double get density => ayahCount > 0 ? totalCount / ayahCount : 0;
}

class PageStat {
  final int pageNumber;
  final int totalCount;
  final TypeCountMap byType;

  const PageStat({
    required this.pageNumber,
    required this.totalCount,
    required this.byType,
  });
}

class JuzStat {
  final int juzId;
  final String nameAr;
  final int startPage;
  final int totalCount;
  final TypeCountMap byType;

  const JuzStat({
    required this.juzId,
    required this.nameAr,
    required this.startPage,
    required this.totalCount,
    required this.byType,
  });
}

class AnalyticsSummary {
  final int totalObservations;
  final int masteredCount;
  final int totalRepeats;
  final int affectedAyahs;
  final int affectedPages;
  final TypeCountMap byType;
  final List<SurahStat> surahStats;
  final List<PageStat> weakestPages;
  final List<JuzStat> juzStats;
  final List<MemorizationObservation> mostRepeated;

  const AnalyticsSummary({
    required this.totalObservations,
    this.masteredCount = 0,
    this.totalRepeats = 0,
    required this.affectedAyahs,
    required this.affectedPages,
    required this.byType,
    required this.surahStats,
    required this.weakestPages,
    required this.juzStats,
    this.mostRepeated = const [],
  });

  int get activeCount =>
      (totalObservations - masteredCount).clamp(0, totalObservations);
}
