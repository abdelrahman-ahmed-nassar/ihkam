import 'dart:convert';
import 'dart:io';

import 'package:qcf_quran/src/data/quran_text.dart';

/// Normalizes Arabic text for matching QUL Uthmani phrases against
/// `qcf_quran`'s plain verse words.
String normalizeArabic(String input) {
  var s = input;
  // Remove invisible joiners/hair spaces before whitespace splitting so words
  // like "صَلَوَ ٰ⁠تࣱ" stay a single token.
  s = s.replaceAll(RegExp(r'[\u200A-\u200F\u202A-\u202E\u2060]'), '');
  // Remove tatweel and Arabic diacritics / Quranic annotation marks.
  s = s.replaceAll(RegExp(r'[\u0640\u064B-\u065F\u0670\u06D6-\u06ED\u0610-\u061A]'), '');
  // Normalize alef variants & hamza carriers.
  s = s
      .replaceAll('\u0671', 'ا') // Alef wasla ٱ
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .replaceAll('ء', '');
  // Keep only Arabic letters and spaces.
  s = s.replaceAll(RegExp(r'[^\u0621-\u064A\s]'), '');
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}

int qcfWordCountFromRaw(String rawQcf) {
  final withoutNewline =
      rawQcf.endsWith('\n') ? rawQcf.substring(0, rawQcf.length - 1) : rawQcf;
  final qcfText = withoutNewline.isNotEmpty
      ? withoutNewline.substring(0, withoutNewline.length - 1)
      : '';
  var count = 0;
  for (final rune in qcfText.runes) {
    if (rune != 0x0A) count++;
  }
  return count;
}

({int start, int end})? findWordRange(
  List<String> ayahNormWords,
  List<String> targetNormWords,
  int minStart,
) {
  if (targetNormWords.isEmpty || ayahNormWords.isEmpty) return null;

  // 1. Exact normalized token sequence match, preferring >= minStart.
  for (final startFrom in [minStart, 0]) {
    for (var i = startFrom; i <= ayahNormWords.length - targetNormWords.length; i++) {
      var matched = true;
      for (var j = 0; j < targetNormWords.length; j++) {
        if (ayahNormWords[i + j] != targetNormWords[j]) {
          matched = false;
          break;
        }
      }
      if (matched) {
        return (start: i, end: i + targetNormWords.length - 1);
      }
    }
  }

  // 2. Joined-string match (handles split/merged prefixes like يا أيها vs يأيها).
  final targetJoined = targetNormWords.join();
  for (final startFrom in [minStart, 0]) {
    for (var i = startFrom; i < ayahNormWords.length; i++) {
      var acc = '';
      for (var j = i; j < ayahNormWords.length; j++) {
        acc += ayahNormWords[j];
        if (acc == targetJoined) {
          return (start: i, end: j);
        }
        if (acc.length > targetJoined.length + 2) break;
      }
    }
  }

  // 3. Allow stripping a leading conjunction (و / ف) on the first word of the
  // ayah match (e.g. "ولن تفعلوا" vs "لن تفعلوا", "فخلف" vs "خلف").
  for (final startFrom in [minStart, 0]) {
    for (var i = startFrom; i <= ayahNormWords.length - targetNormWords.length; i++) {
      final first = ayahNormWords[i];
      final strippedFirst = (first.startsWith('و') || first.startsWith('ف')) &&
              first.length > 1
          ? first.substring(1)
          : first;
      if (strippedFirst != targetNormWords[0]) continue;
      var matched = true;
      for (var j = 1; j < targetNormWords.length; j++) {
        if (ayahNormWords[i + j] != targetNormWords[j]) {
          matched = false;
          break;
        }
      }
      if (matched) {
        return (start: i, end: i + targetNormWords.length - 1);
      }
    }
  }

  // 4. Single-word / boundary prefix-suffix tolerance (e.g. Uthmani silent letters).
  if (targetNormWords.length == 1) {
    final t = targetNormWords.first;
    for (final startFrom in [minStart, 0]) {
      for (var i = startFrom; i < ayahNormWords.length; i++) {
        final w = ayahNormWords[i];
        if (w.contains(t) || t.contains(w)) {
          if ((w.length - t.length).abs() <= 2) {
            return (start: i, end: i);
          }
        }
      }
    }
  }

  return null;
}

void main() {
  const path = 'assets/gharib/al-muyassar-fi-al-gharib.json';
  final file = File(path);
  final data = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;

  final quranByKey = <String, Map<String, dynamic>>{};
  for (final row in quranText) {
    final m = row as Map<String, dynamic>;
    quranByKey['${m['surah_number']}:${m['verse_number']}'] = m;
  }

  var totalEntries = 0;
  var matchedEntries = 0;
  var unmatchedEntries = 0;
  var countMismatches = 0;
  final unmatchedSamples = <String>[];

  for (final mapEntry in data.entries) {
    final row = quranByKey[mapEntry.key];
    if (row == null) continue;

    final plainVerse = (row['content'] as String).trim();
    final plainWords = plainVerse.split(RegExp(r'\s+'));
    final ayahNormWords = plainWords.map(normalizeArabic).toList(growable: false);

    final list = (mapEntry.value as List).cast<Map<String, dynamic>>();
    var minStart = 0;
    for (final item in list) {
      totalEntries++;
      final word = (item['word'] as String? ?? '').trim();
      final targetNorm = normalizeArabic(word)
          .split(' ')
          .where((w) => w.isNotEmpty)
          .toList(growable: false);

      final range = findWordRange(ayahNormWords, targetNorm, minStart);
      if (range != null && range.end < plainWords.length) {
        item['startWord'] = range.start;
        item['endWord'] = range.end;
        minStart = range.end + 1;
        matchedEntries++;
      } else {
        item.remove('startWord');
        item.remove('endWord');
        unmatchedEntries++;
        if (unmatchedSamples.length < 15) {
          unmatchedSamples.add('${mapEntry.key} | "$word" | plain="${plainWords.join(' ')}"');
        }
      }
    }
  }

  file.writeAsStringSync(jsonEncode(data));
  stdout.writeln(
    'Total: $totalEntries | Matched: $matchedEntries | Unmatched: $unmatchedEntries | Plain-vs-QCF count mismatches: $countMismatches',
  );
  for (final s in unmatchedSamples) {
    stdout.writeln('  UNMATCHED: $s');
  }
}
