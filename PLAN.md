# Ihkam — Quran reader plan

Build a simple offline Flutter app for Android and iOS with one reading layout. The target edition is the 604-page Madinah Mushaf in Hafs ‘an ‘Asim, with the printed page and line breaks preserved.

Use [`qcf_quran_plus`](https://pub.dev/packages/qcf_quran_plus) for the Mushaf renderer and Quran metadata. Flutter handles the surrounding controls. The app can read bundled content and store preferences on the device.

## Phase 1 — Prove the renderer

- [x] Initialize the Flutter project for Android and iOS. Add and lock the resolved `qcf_quran_plus` dependency.
- [x] Create a single proof-of-concept screen. Initialize the package’s QCF fonts, then show `QuranPageView` with one page at a time and Tajweed coloring disabled.
- [x] Add a temporary way to jump straight to pages **1, 2, 3, 42, and 604**. Check that the displayed page number agrees with the Mushaf page, including at both ends of the pager.
- [ ] Recheck the five pages against the same [Hafs edition from the King Fahd Glorious Quran Printing Complex](https://qurancomplex.gov.sa/wp-content/uploads/isdarat/hafs/standard39-2.pdf). Check the special openings on pages 1 and 2, regular line breaks on pages 3 and 42, and the final Surah transitions on page 604. Verify letters, diacritics, ayah markers, Surah headings, and Basmala wherever they appear.
- [ ] Run on Android and iOS using compact and larger phone sizes. Check readability, clipping, right-to-left swipe direction, and page changes near both ends.
- [ ] Cold-start a fresh install in airplane mode and open all five sample pages. Record any startup delay, blank pages, or missing glyphs.

The Flutter test passed at 375 × 667 and 430 × 932 logical pixels. It loaded the bundled QCF fonts, jumped to all five samples, checked an RTL swipe, and verified the first and last page controls. A later visual check on page 3 found that the package reversed verse fragments sharing a line. The project uses the documented renderer directly. Version 0.1.1 still displays those fragments out of order. The page 3 visual regression test records the expected order and is skipped until the upstream renderer is fixed. Repeat the print comparison and verify any extra outlines around ayah markers on mobile before accepting the renderer.

Native checks remain open. The configured Android emulator is missing its system image, and the debug APK build stalled while downloading Gradle 9.3.1. Xcode reported no simulator destination, and the configured iPhones point to an unavailable runtime.

**Ready for Phase 2 when** all five pages match the reference in content and line breaks, fit on the tested phones, and load offline. If the renderer has unresolved fidelity or offline issues, repeat the same checks with [`mushaf_text`](https://pub.dev/packages/mushaf_text). The sample is a renderer check. Full-edition verification is a separate release task.

## Phase 2 — Build the reader MVP

- Open directly into a single-page reader with horizontal right-to-left page turns.
- Show the current Surah, Juz, and page number. Let readers hide the controls while reading.
- Provide a “Go to page” picker with a valid range of 1–604.
- Save the last-read page on the device and reopen it on launch. Use `shared_preferences` for simple local preferences.
- Offer light and dark reading themes with the same Mushaf layout.

## Phase 3 — Verify and prepare for release

- Test the full page range for missing or blank pages. Review representative page boundaries and special layouts against the reference.
- Verify offline first launch and relaunch, saved reading position, navigation boundaries, and legibility in both themes.
- Measure startup time and page-turn responsiveness on phones. Tune preloading if measurements show a problem.
- Confirm the redistribution terms for the bundled Quran data and fonts and include the required notices.

Surah and Juz indexes, bookmarks, search, audio, translations, Tafsir, and a Tajweed toggle are candidates for later releases.
