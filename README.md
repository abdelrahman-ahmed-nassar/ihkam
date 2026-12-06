# Ihkam

A Flutter prototype for reading the 604-page Hafs Madinah Mushaf, one page at a time. The reader uses the documented [`qcf_quran_plus` Mushaf widget and startup font loader](https://pub.dev/packages/qcf_quran_plus#mushaf-page-mode). The package extracts the bundled fonts on first launch and reuses them on later launches.

With an Android or iOS device connected or a simulator running:

```sh
flutter pub get
flutter run
```

Swipe right to advance. Tap the surah, page, or juz at the top of the Mushaf to open the index. Search or browse the surah, juz, page, and quarter tabs to jump to a reading location.

Run `flutter analyze` to check the prototype locally. See [PLAN.md](PLAN.md) for the Phase 1 validation checklist.
