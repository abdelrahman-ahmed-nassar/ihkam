import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/quran_metadata.dart';

/// Tracks revealed global ayah IDs during a Self-Test review session.
class SelfTestRevealState {
  Set<int> _revealedGlobalAyahs = const {};

  Set<int> get revealedGlobalAyahs => Set.unmodifiable(_revealedGlobalAyahs);

  bool isAyahRevealed(int surah, int verse) =>
      _revealedGlobalAyahs.contains(globalAyahId(surah, verse));

  /// Reveals the next hidden ayah on [pageNumber] and returns `true`, or
  /// returns `false` if every ayah on [pageNumber] is already revealed.
  bool revealNextForPage(int pageNumber) {
    final ranges = getPageData(pageNumber);
    for (final r in ranges) {
      final surah = int.parse(r['surah'].toString());
      final start = int.parse(r['start'].toString());
      final end = int.parse(r['end'].toString());
      for (var v = start; v <= end; v++) {
        final id = globalAyahId(surah, v);
        if (!_revealedGlobalAyahs.contains(id)) {
          _revealedGlobalAyahs = {..._revealedGlobalAyahs, id};
          return true;
        }
      }
    }
    return false;
  }

  /// Hides all ayahs on [pageNumber], returning `true` if any state changed.
  bool hidePage(int pageNumber) {
    final ranges = getPageData(pageNumber);
    final updated = Set<int>.from(_revealedGlobalAyahs);
    var changed = false;
    for (final r in ranges) {
      final surah = int.parse(r['surah'].toString());
      final start = int.parse(r['start'].toString());
      final end = int.parse(r['end'].toString());
      for (var v = start; v <= end; v++) {
        if (updated.remove(globalAyahId(surah, v))) {
          changed = true;
        }
      }
    }
    if (changed) {
      _revealedGlobalAyahs = Set<int>.unmodifiable(updated);
    }
    return changed;
  }

  void reset() {
    _revealedGlobalAyahs = const {};
  }
}
