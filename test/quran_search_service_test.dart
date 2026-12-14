import 'package:flutter_test/flutter_test.dart';
import 'package:ihkam/features/mushaf/data/quran_search_service.dart';
import 'package:qcf_quran/qcf_quran.dart';

void main() {
  final service = QuranSearchService.instance;

  test('warmUp builds index in background isolate', () async {
    await service.warmUp();
    expect(service.isReady, isTrue);
  });

  test('empty or single-letter queries return empty response', () {
    expect(service.search('').results, isEmpty);
    expect(service.search('   ').results, isEmpty);
    expect(service.search('و').results, isEmpty);
    expect(service.isQueryTooShort(''), isFalse);
    expect(service.isQueryTooShort('   '), isFalse);
    expect(service.isQueryTooShort('و'), isTrue);
    expect(service.isQueryTooShort('قل'), isFalse);
  });

  test('matches without diacritics and folds hamza variants', () {
    final res = service.search('اولئك على هدى');
    expect(res.results, isNotEmpty);
    final match = res.results.firstWhere((r) => r.surah == 2 && r.verse == 5);
    expect(match.page, getPageNumber(2, 5));
  });

  test('matches words with Arabic proclitics and Uthmani spelling', () {
    final res = service.search('صلاة');
    expect(res.results, isNotEmpty);
    final match = res.results.firstWhere((r) => r.surah == 2 && r.verse == 3);
    expect(match.page, getPageNumber(2, 3));
  });

  test('ranks exact phrase matches above scattered word matches', () {
    final res = service.search('الرحمن الرحيم');
    expect(res.results, isNotEmpty);
    final top = res.results.first;
    expect(top.score, greaterThanOrEqualTo(130));
    expect(top.matchedWordRanges, isNotEmpty);
    expect(top.page, getPageNumber(top.surah, top.verse));
  });

  test('applies surahFilter while keeping global surahCounts', () {
    final res = service.search('الحمد لله', surahFilter: 1);
    expect(res.results, isNotEmpty);
    expect(res.results.every((r) => r.surah == 1), isTrue);
    expect(res.surahCounts.length, greaterThan(1));
  });
}
