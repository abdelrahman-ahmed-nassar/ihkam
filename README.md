# Ihkam

A Flutter prototype for reading the 604-page Hafs Madinah Mushaf, one page at a time. The renderer uses the QCF fonts bundled with `qcf_quran_plus` and loads them into memory at startup.

With an Android or iOS device connected or a simulator running:

```sh
flutter pub get
flutter run
```

Swipe right to advance, or use the arrows. The buttons below the page counter jump directly to pages 1, 2, 3, 42, and 604 for verification.

Run `flutter analyze` and `flutter test` to check the prototype locally. See [PLAN.md](PLAN.md) for the Phase 1 validation checklist.
