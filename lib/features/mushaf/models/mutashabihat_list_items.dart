import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/qcf_text_helper.dart';
import '../../../core/utils/arabic_search.dart';
import '../../memorization/data/observation_repository.dart';
import '../../memorization/models/memorization_observation.dart';
import 'mutashabihat_models.dart';

enum MutashabihatSort {
  mushafOrder('ترتيب المصحف'),
  mostRepeated('الأكثر تكراراً');

  final String labelAr;
  const MutashabihatSort(this.labelAr);
}

enum MutashabihatKind {
  all('الكل'),
  phrases('العبارات المشتركة'),
  similar('آيات قريبة'),
  personal('متشابهاتي');

  final String labelAr;
  const MutashabihatKind(this.labelAr);
}

class PersonalMutashabihatEntry {
  final PersonalMutashabihatGroup group;
  final Set<int> surahIds;
  final String normalizedSearchText;

  PersonalMutashabihatEntry({
    required this.group,
    required this.surahIds,
    required this.normalizedSearchText,
  });

  factory PersonalMutashabihatEntry.fromModel(PersonalMutashabihatGroup group) {
    final surahIds = <int>{};
    final textParts = <String>[group.name];
    for (final obs in group.observations) {
      surahIds.add(obs.start.surah);
      textParts.add(getSurahNameArabic(obs.start.surah));
      textParts.add(
        getVerse(obs.start.surah, obs.start.verse, verseEndSymbol: false),
      );
      if (obs.note != null && obs.note!.isNotEmpty) {
        textParts.add(obs.note!);
      }
    }
    return PersonalMutashabihatEntry(
      group: group,
      surahIds: surahIds,
      normalizedSearchText: normalizeArabicForSearch(textParts.join(' ')),
    );
  }
}

class UngroupedPersonalEntry {
  final MemorizationObservation observation;
  final String normalizedSearchText;

  UngroupedPersonalEntry({
    required this.observation,
    required this.normalizedSearchText,
  });

  factory UngroupedPersonalEntry.fromObservation(MemorizationObservation obs) {
    final parts = <String>[
      getSurahNameArabic(obs.start.surah),
      getVerse(obs.start.surah, obs.start.verse, verseEndSymbol: false),
      if (obs.note != null && obs.note!.isNotEmpty) obs.note!,
    ];
    return UngroupedPersonalEntry(
      observation: obs,
      normalizedSearchText: normalizeArabicForSearch(parts.join(' ')),
    );
  }
}

sealed class MutashabihatListItem {
  int get sortSurah;
  int get sortVerse;
  int get sortWordStart;
  int get repeatCount;
  int get ayahCount;
}

final class PhraseListItem extends MutashabihatListItem {
  final MutashabihatGlobalPhrase phrase;
  PhraseListItem(this.phrase);

  @override
  int get sortSurah => phrase.matches.first.surah;
  @override
  int get sortVerse => phrase.matches.first.verse;
  @override
  int get sortWordStart => phrase.matches.first.ranges.first.start;
  @override
  int get repeatCount => phrase.totalCount;
  @override
  int get ayahCount => phrase.ayahCount;
}

final class SimilarListItem extends MutashabihatListItem {
  final SimilarAyahGlobalGroup group;
  SimilarListItem(this.group);

  @override
  int get sortSurah => group.surah;
  @override
  int get sortVerse => group.verse;
  @override
  int get sortWordStart => 0;
  @override
  int get repeatCount => group.matches.length;
  @override
  int get ayahCount => group.matches.length;
}

final class PersonalListItem extends MutashabihatListItem {
  final PersonalMutashabihatEntry item;
  PersonalListItem(this.item);

  @override
  int get sortSurah => item.group.observations.isEmpty
      ? 1
      : item.group.observations.first.start.surah;
  @override
  int get sortVerse => item.group.observations.isEmpty
      ? 1
      : item.group.observations.first.start.verse;
  @override
  int get sortWordStart => item.group.observations.isEmpty
      ? 0
      : item.group.observations.first.start.wordIndex;
  @override
  int get repeatCount => item.group.observations.length;
  @override
  int get ayahCount => item.group.observations.length;
}

final class UngroupedPersonalListItem extends MutashabihatListItem {
  final UngroupedPersonalEntry item;
  UngroupedPersonalListItem(this.item);

  @override
  int get sortSurah => item.observation.start.surah;
  @override
  int get sortVerse => item.observation.start.verse;
  @override
  int get sortWordStart => item.observation.start.wordIndex;
  @override
  int get repeatCount => 1;
  @override
  int get ayahCount => 1;
}

Map<int, int> countMutashabihatBySurah({
  required List<MutashabihatGlobalPhrase> phrases,
  required List<SimilarAyahGlobalGroup> similar,
  required List<PersonalMutashabihatEntry> personal,
  required List<UngroupedPersonalEntry> ungrouped,
}) {
  final counts = <int, int>{};
  void incrementAll(Iterable<int> surahIds) {
    for (final id in surahIds) {
      counts[id] = (counts[id] ?? 0) + 1;
    }
  }

  for (final item in phrases) {
    incrementAll(item.surahIds);
  }
  for (final group in similar) {
    incrementAll(group.surahIds);
  }
  for (final group in personal) {
    incrementAll(group.surahIds);
  }
  for (final item in ungrouped) {
    final surahId = item.observation.start.surah;
    counts[surahId] = (counts[surahId] ?? 0) + 1;
  }
  return counts;
}

List<MutashabihatListItem> filterAndSortMutashabihatItems({
  required List<MutashabihatGlobalPhrase> phrases,
  required List<SimilarAyahGlobalGroup> similarGroups,
  required List<PersonalMutashabihatEntry> personalGroups,
  required List<UngroupedPersonalEntry> ungroupedPersonal,
  required MutashabihatKind kind,
  required MutashabihatSort sort,
  required int? selectedSurah,
  required String query,
}) {
  final normalizedQuery = normalizeArabicForSearch(query);
  final filtered = <MutashabihatListItem>[];

  bool matches(Set<int> surahIds, String normalizedText) {
    if (selectedSurah != null && !surahIds.contains(selectedSurah)) {
      return false;
    }
    if (normalizedQuery.isNotEmpty &&
        !normalizedText.contains(normalizedQuery)) {
      return false;
    }
    return true;
  }

  if (kind == MutashabihatKind.all || kind == MutashabihatKind.phrases) {
    for (final p in phrases) {
      if (matches(p.surahIds, p.normalizedSearchText)) {
        filtered.add(PhraseListItem(p));
      }
    }
  }

  if (kind == MutashabihatKind.all || kind == MutashabihatKind.similar) {
    for (final g in similarGroups) {
      if (matches(g.surahIds, g.normalizedSearchText)) {
        filtered.add(SimilarListItem(g));
      }
    }
  }

  if (kind == MutashabihatKind.all || kind == MutashabihatKind.personal) {
    for (final g in personalGroups) {
      if (matches(g.surahIds, g.normalizedSearchText)) {
        filtered.add(PersonalListItem(g));
      }
    }
    for (final u in ungroupedPersonal) {
      if (selectedSurah != null &&
          u.observation.start.surah != selectedSurah) {
        continue;
      }
      if (normalizedQuery.isNotEmpty &&
          !u.normalizedSearchText.contains(normalizedQuery)) {
        continue;
      }
      filtered.add(UngroupedPersonalListItem(u));
    }
  }

  filtered.sort((a, b) {
    final aUngrouped = a is UngroupedPersonalListItem ? 1 : 0;
    final bUngrouped = b is UngroupedPersonalListItem ? 1 : 0;
    if (aUngrouped != bUngrouped) return aUngrouped.compareTo(bUngrouped);
    if (sort == MutashabihatSort.mostRepeated) {
      final countCmp = b.repeatCount.compareTo(a.repeatCount);
      if (countCmp != 0) return countCmp;
      final ayahCmp = b.ayahCount.compareTo(a.ayahCount);
      if (ayahCmp != 0) return ayahCmp;
    }
    final sCmp = a.sortSurah.compareTo(b.sortSurah);
    if (sCmp != 0) return sCmp;
    final vCmp = a.sortVerse.compareTo(b.sortVerse);
    if (vCmp != 0) return vCmp;
    return a.sortWordStart.compareTo(b.sortWordStart);
  });

  return filtered;
}

String extractPhraseQcf(MutashabihatGlobalPhrase phrase) {
  final glyphs = extractQcfGlyphs(phrase.sourceSurah, phrase.sourceVerse);
  if (glyphs.isEmpty || phrase.sourceRanges.isEmpty) return '';
  final mapped = mapUthmaniWordRangesToQcfGlyphRanges(
    surah: phrase.sourceSurah,
    verse: phrase.sourceVerse,
    glyphCount: glyphs.length,
    wordRanges: phrase.sourceRanges,
  );
  if (mapped.isEmpty) return '';
  final start = mapped.first.start.clamp(0, glyphs.length - 1);
  final end = (mapped.first.end + 1).clamp(start + 1, glyphs.length);
  return glyphs.sublist(start, end).join();
}
