import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ihkam/core/database/app_database.dart';
import 'package:ihkam/core/quran/qcf_text_helper.dart';
import 'package:ihkam/core/quran/quran_metadata.dart';
import 'package:ihkam/features/memorization/data/analytics_repository.dart';
import 'package:ihkam/features/memorization/data/observation_repository.dart';
import 'package:ihkam/features/memorization/data/session_repository.dart';
import 'package:ihkam/features/memorization/models/memorization_observation.dart';
import 'package:ihkam/features/memorization/models/observation_display_mode.dart';
import 'package:ihkam/features/memorization/models/review_session.dart';
import 'package:ihkam/features/mushaf/controllers/mushaf_observation_controller.dart';
import 'package:ihkam/features/memorization/utils/flashcard_text_helper.dart';
import 'package:ihkam/features/memorization/utils/observation_text_helper.dart';
import 'package:ihkam/features/mushaf/data/bookmark_repository.dart';
import 'package:ihkam/features/mushaf/data/mutashabihat_repository.dart';
import 'package:ihkam/features/mushaf/data/tadabbur_repository.dart';
import 'package:ihkam/features/mushaf/pages/mutashabihat_list_page.dart';
import 'package:ihkam/features/mushaf/pages/quran_page.dart';
import 'package:ihkam/features/mushaf/widgets/ayah_mutashabihat_tab.dart';
import 'package:ihkam/core/theme/app_colors.dart';
import 'package:ihkam/features/mushaf/widgets/mushaf_page.dart';
import 'package:ihkam/features/mushaf/widgets/mushaf_product_tour.dart';
import 'package:ihkam/features/mushaf/widgets/mushaf_top_hud.dart';
import 'package:ihkam/main.dart';
import 'package:qcf_quran/qcf_quran.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;

  setUp(() {
    AppDatabase.instance = AppDatabase.withPath(
      inMemoryDatabasePath,
    );
  });

  tearDown(() async {
    await AppDatabase.instance.close();
  });

  final deviceSizes = <String, Size>{
    'small phone': const Size(320, 568),
    'iPhone portrait': const Size(393, 852),
    'iPad portrait': const Size(820, 1180),
    'iPad landscape': const Size(1180, 820),
  };

  for (final entry in deviceSizes.entries) {
    testWidgets('renders full Mushaf page within ${entry.key}', (tester) async {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const IhkamApp());
      await tester.pump();

      final mushafPageFinder = find.byType(MushafPage);
      expect(mushafPageFinder, findsOneWidget);

      final rect = tester.getRect(mushafPageFinder);
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(entry.value.width + 0.01));
      expect(rect.bottom, lessThanOrEqualTo(entry.value.height + 0.01));
    });
  }

  testWidgets('resumes on initialPageNumber and saves on page change', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const IhkamApp(initialPageNumber: 42));
    await tester.pump();

    final page = tester.widget<MushafPage>(find.byType(MushafPage));
    expect(page.pageNumber, 42);

    // RTL horizontal paging: dragging right advances page.
    await tester.drag(find.byType(PageView), const Offset(500, 0));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(QuranPage.lastPageKey), 43);
  });

  testWidgets('opens index from top HUD and jumps to selected surah', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const IhkamApp(initialPageNumber: 1));
    await tester.pump();

    // Tap the surah item in the top HUD bar.
    await tester.tap(find.textContaining('الفاتحة'));
    await tester.pumpAndSettle();

    expect(find.text('الفهرس'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(TabBar),
        matching: find.text('السورة'),
      ),
      findsOneWidget,
    );
    expect(find.text('الجزء'), findsOneWidget);
    expect(find.text('الصفحة'), findsOneWidget);

    // Select Surah Al-Baqarah (page 2).
    await tester.tap(find.text('٢. البقرة'));
    await tester.pumpAndSettle();

    final page = tester.widget<MushafPage>(find.byType(MushafPage));
    expect(page.pageNumber, 2);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(QuranPage.lastPageKey), 2);
  });

  test('ObservationRepository persists, updates, and deletes word ranges', () async {
    final inserted = await ObservationRepository.instance.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 1,
        a: const WordPosition(surah: 1, verse: 2, wordIndex: 3),
        b: const WordPosition(surah: 1, verse: 2, wordIndex: 1),
        type: ObservationType.mistake,
      ),
    );

    expect(inserted.id, isNotNull);
    expect(inserted.start, const WordPosition(surah: 1, verse: 2, wordIndex: 1));
    expect(inserted.end, const WordPosition(surah: 1, verse: 2, wordIndex: 3));

    var pageItems = await ObservationRepository.instance.getObservationsForPage(1);
    expect(pageItems, hasLength(1));
    expect(pageItems.first.type, ObservationType.mistake);

    await ObservationRepository.instance.updateObservation(
      inserted.id!,
      type: ObservationType.hesitation,
      note: 'توقف بسيط',
    );
    pageItems = await ObservationRepository.instance.getObservationsForPage(1);
    expect(pageItems.first.type, ObservationType.hesitation);
    expect(pageItems.first.note, 'توقف بسيط');

    await ObservationRepository.instance.updateObservation(
      inserted.id!,
      type: ObservationType.hesitation,
      note: null,
    );
    pageItems = await ObservationRepository.instance.getObservationsForPage(1);
    expect(pageItems.first.note, isNull);

    await ObservationRepository.instance.deleteObservation(inserted.id!);
    pageItems = await ObservationRepository.instance.getObservationsForPage(1);
    expect(pageItems, isEmpty);
  });

  test('AppDatabase.database deduplicates concurrent open calls', () async {
    final results = await Future.wait([
      AppDatabase.instance.database,
      AppDatabase.instance.database,
      AppDatabase.instance.database,
    ]);
    expect(identical(results[0], results[1]), isTrue);
    expect(identical(results[1], results[2]), isTrue);
  });

  test('extractObservationQcfSnippet matches exact QCF glyphs in Al-Baqarah 286', () {
    final qcfGlyphs = [
      for (final r in getVerseQCF(2, 286, verseEndSymbol: false).runes)
        if (r != 0x0A) String.fromCharCode(r),
    ];
    final observation = MemorizationObservation.normalized(
      pageNumber: 49,
      a: const WordPosition(surah: 2, verse: 286, wordIndex: 28),
      b: const WordPosition(surah: 2, verse: 286, wordIndex: 30),
      type: ObservationType.hesitation,
    );
    expect(
      extractObservationQcfSnippet(observation),
      qcfGlyphs.sublist(28, 31).join(),
    );
  });

  testWidgets('long-press drag selects words, saves observation, and lists it', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const IhkamApp(initialPageNumber: 1));
    await tester.pumpAndSettle();

    final mushafRichText = find.descendant(
      of: find.byType(MushafPage),
      matching: find.byType(RichText),
    );
    final textRect = tester.getRect(mushafRichText.first);
    final startPos = textRect.center + const Offset(30, 40);
    final endPos = textRect.center + const Offset(-30, 40);

    final gesture = await tester.startGesture(startPos);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await gesture.moveTo(endPos);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    // Observation picker bottom sheet should appear.
    expect(find.text('تسجيل موضع'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'مراجعة المد');
    await tester.tap(find.text('خطأ'));
    await tester.pumpAndSettle();

    final saved = await ObservationRepository.instance.getObservationsForPage(1);
    expect(saved, hasLength(1));
    expect(saved.first.type, ObservationType.mistake);
    expect(saved.first.note, 'مراجعة المد');

    // Open ObservationsPage from the settings drawer and verify it appears.
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('مواضع الإحكام'));
    await tester.pumpAndSettle();

    expect(find.text('خطأ'), findsWidgets);
    expect(find.text('مراجعة المد'), findsOneWidget);
    expect(find.textContaining('الفاتحة'), findsWidgets);
  });

  testWidgets('toggles showing and hiding review markers on the Mushaf page', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await ObservationRepository.instance.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 1,
        a: const WordPosition(surah: 1, verse: 1, wordIndex: 0),
        b: const WordPosition(surah: 1, verse: 1, wordIndex: 1),
        type: ObservationType.mistake,
      ),
    );

    await tester.pumpWidget(const IhkamApp(initialPageNumber: 1));
    await tester.pumpAndSettle();

    expect(
      tester.widget<MushafPage>(find.byType(MushafPage)).observations,
      hasLength(1),
    );
    expect(
      tester.widget<MushafPage>(find.byType(MushafPage)).displayMode,
      ObservationDisplayMode.textColor,
    );

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();

    expect(find.text('علامات الإحكام'), findsOneWidget);
    await tester.tap(find.text('إيقاف'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<MushafPage>(find.byType(MushafPage)).observations,
      isEmpty,
    );

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(QuranPage.showMarkersKey), isFalse);
    expect(prefs.getString(QuranPage.displayModeKey), 'off');

    await tester.tap(find.text('تسطير'));
    await tester.pumpAndSettle();

    final mushafAfterUnderline =
        tester.widget<MushafPage>(find.byType(MushafPage));
    expect(mushafAfterUnderline.observations, hasLength(1));
    expect(
      prefs.getString(QuranPage.displayModeKey),
      'underline',
    );
    expect(prefs.getBool(QuranPage.showMarkersKey), isTrue);

    final underlinePaint = tester.widget<CustomPaint>(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is MushafDottedUnderlinePainter,
      ),
    );
    final painter = underlinePaint.painter! as MushafDottedUnderlinePainter;
    final segments = painter.segmentsListenable.value;
    expect(segments, isNotEmpty);
    expect(segments.first.color, ObservationType.mistake.swatchColor);

    await tester.tap(find.text('تظليل'));
    await tester.pumpAndSettle();

    expect(painter.segmentsListenable.value, isEmpty);

    expect(
      tester.widget<MushafPage>(find.byType(MushafPage)).observations,
      hasLength(1),
    );
    expect(prefs.getBool(QuranPage.showMarkersKey), isTrue);
    expect(prefs.getString(QuranPage.displayModeKey), 'markers');

    await tester.tap(find.text('تلوين'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<MushafPage>(find.byType(MushafPage)).observations,
      hasLength(1),
    );
    expect(prefs.getBool(QuranPage.showMarkersKey), isTrue);
    expect(prefs.getString(QuranPage.displayModeKey), 'text_color');

    final richTexts = tester.widgetList<RichText>(
      find.descendant(
        of: find.byType(MushafPage),
        matching: find.byType(RichText),
      ),
    );
    final coloredSpans = <TextSpan>[];
    for (final richText in richTexts) {
      final rootSpan = richText.text;
      if (rootSpan is TextSpan) {
        rootSpan.visitChildren((span) {
          if (span is TextSpan &&
              span.style?.color == ObservationType.mistake.gradedTextColor(1)) {
            coloredSpans.add(span);
          }
          return true;
        });
      }
    }
    expect(coloredSpans, isNotEmpty);
    expect(coloredSpans.every((s) => s.style?.backgroundColor == null), isTrue);
  });

  testWidgets('filters Mushaf markers by observation type in settings drawer', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await ObservationRepository.instance.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 1,
        a: const WordPosition(surah: 1, verse: 1, wordIndex: 0),
        b: const WordPosition(surah: 1, verse: 1, wordIndex: 1),
        type: ObservationType.mistake,
      ),
    );
    await ObservationRepository.instance.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 1,
        a: const WordPosition(surah: 1, verse: 2, wordIndex: 0),
        b: const WordPosition(surah: 1, verse: 2, wordIndex: 1),
        type: ObservationType.hesitation,
      ),
    );

    await tester.pumpWidget(const IhkamApp(initialPageNumber: 1));
    await tester.pumpAndSettle();

    expect(
      tester.widget<MushafPage>(find.byType(MushafPage)).observations,
      hasLength(2),
    );

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();

    // Unselect hesitation type.
    await tester.tap(find.text('تردد'));
    await tester.pumpAndSettle();

    var obs = tester.widget<MushafPage>(find.byType(MushafPage)).observations;
    expect(obs, hasLength(1));
    expect(obs.single.type, ObservationType.mistake);

    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getStringList(QuranPage.visibleMarkerTypesKey),
      isNot(contains(ObservationType.hesitation.key)),
    );

    // Re-select hesitation type.
    await tester.tap(find.text('تردد'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<MushafPage>(find.byType(MushafPage)).observations,
      hasLength(2),
    );

    // Turning off display mode hides the type filter chips.
    await tester.tap(find.text('إيقاف'));
    await tester.pumpAndSettle();

    expect(find.text('تردد'), findsNothing);
    expect(
      tester.widget<MushafPage>(find.byType(MushafPage)).observations,
      isEmpty,
    );
  });

  testWidgets(
      'filters observations by type chip and verse/note search', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await ObservationRepository.instance.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 1,
        a: const WordPosition(surah: 1, verse: 1, wordIndex: 0),
        b: const WordPosition(surah: 1, verse: 1, wordIndex: 1),
        type: ObservationType.mistake,
        note: 'نسيان البسملة',
      ),
    );
    await ObservationRepository.instance.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 2,
        a: const WordPosition(surah: 2, verse: 1, wordIndex: 0),
        b: const WordPosition(surah: 2, verse: 1, wordIndex: 0),
        type: ObservationType.hesitation,
        note: 'توقف في الم',
      ),
    );

    await tester.pumpWidget(const IhkamApp(initialPageNumber: 1));
    await tester.pumpAndSettle();

    // Open ObservationsPage from settings drawer.
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('مواضع الإحكام'));
    await tester.pumpAndSettle();

    expect(find.text('نسيان البسملة'), findsOneWidget);
    expect(find.text('توقف في الم'), findsOneWidget);

    // Filter by Surah using the Surah filter chip.
    await tester.tap(find.text('السورة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('٢. البقرة'));
    await tester.pumpAndSettle();
    expect(find.text('توقف في الم'), findsOneWidget);
    expect(find.text('نسيان البسملة'), findsNothing);

    // Clear Surah filter.
    await tester.tap(
      find.descendant(
        of: find.byType(InputChip),
        matching: find.byIcon(Icons.close),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('نسيان البسملة'), findsOneWidget);

    // Filter by type chip 'خطأ'.
    await tester.tap(
      find.descendant(
        of: find.byType(ChoiceChip),
        matching: find.text('خطأ'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('نسيان البسملة'), findsOneWidget);
    expect(find.text('توقف في الم'), findsNothing);

    // Reset type filter to 'الكل'.
    await tester.tap(find.text('الكل'));
    await tester.pumpAndSettle();

    // Search bar should NOT match surah name 'الفاتحة' or type 'تردد'.
    await tester.enterText(find.byType(TextField), 'تردد');
    await tester.pumpAndSettle();
    expect(find.text('توقف في الم'), findsNothing);

    // Search bar SHOULD match note text.
    await tester.enterText(find.byType(TextField), 'البسملة');
    await tester.pumpAndSettle();
    expect(find.text('نسيان البسملة'), findsOneWidget);
  });

  test('AnalyticsRepository aggregates surah, page, and juz stats', () async {
    await ObservationRepository.instance.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 1,
        a: const WordPosition(surah: 1, verse: 1, wordIndex: 0),
        b: const WordPosition(surah: 1, verse: 1, wordIndex: 1),
        type: ObservationType.mistake,
      ),
    );
    await ObservationRepository.instance.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 2,
        a: const WordPosition(surah: 2, verse: 1, wordIndex: 0),
        b: const WordPosition(surah: 2, verse: 1, wordIndex: 0),
        type: ObservationType.hesitation,
      ),
    );
    await ObservationRepository.instance.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 2,
        a: const WordPosition(surah: 2, verse: 2, wordIndex: 0),
        b: const WordPosition(surah: 2, verse: 2, wordIndex: 0),
        type: ObservationType.mistake,
      ),
    );

    final summary = await AnalyticsRepository.instance.loadSummary();
    expect(summary.totalObservations, 3);
    expect(summary.affectedAyahs, 3);
    expect(summary.affectedPages, 2);
    expect(summary.byType[ObservationType.mistake], 2);
    expect(summary.byType[ObservationType.hesitation], 1);

    expect(summary.surahStats.first.surahId, 2);
    expect(summary.surahStats.first.totalCount, 2);
    expect(summary.weakestPages.first.pageNumber, 2);
    expect(summary.weakestPages.first.totalCount, 2);
    expect(summary.juzStats.first.juzId, 1);
    expect(summary.juzStats.first.totalCount, 3);

    final mistakesOnly = await AnalyticsRepository.instance.loadSummary(
      filterType: ObservationType.mistake,
    );
    expect(mistakesOnly.totalObservations, 2);
    expect(mistakesOnly.affectedPages, 2);
  });

  testWidgets('opens analytics from settings drawer and jumps to weakest page', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await ObservationRepository.instance.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 2,
        a: const WordPosition(surah: 2, verse: 1, wordIndex: 0),
        b: const WordPosition(surah: 2, verse: 1, wordIndex: 0),
        type: ObservationType.mistake,
      ),
    );

    await tester.pumpWidget(const IhkamApp(initialPageNumber: 1));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('الإحصائيات والتحليلات'),
      150,
      scrollable: find.descendant(
        of: find.byType(Drawer),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.text('الإحصائيات والتحليلات'));
    await tester.pumpAndSettle();

    expect(find.text('الإحصائيات والتحليلات'), findsOneWidget);
    expect(find.text('ترتيب السور'), findsOneWidget);
    expect(find.text('أكثر الصفحات مواضع مراجعة'), findsOneWidget);
    expect(find.text('توزيع الأجزاء'), findsOneWidget);

    // Toggle density mode.
    await tester.tap(find.text('الكثافة'));
    await tester.pumpAndSettle();

    // Tap weakest page (page 2) to jump back to Mushaf page 2.
    await tester.tap(find.text('صفحة ٢'));
    await tester.pumpAndSettle();

    final page = tester.widget<MushafPage>(find.byType(MushafPage));
    expect(page.pageNumber, 2);
  });

  test('ayahFromGlobalId resolves surah and verse accurately', () {
    expect(ayahFromGlobalId(1), (surah: 1, verse: 1));
    expect(ayahFromGlobalId(8), (surah: 2, verse: 1));
    expect(ayahFromGlobalId(293), (surah: 2, verse: 286));
  });

  test('pageMeta resolves start-of-page rubId, rubJuzId, and rubInJuz', () {
    expect(pageMeta(1).rubId, 1);
    expect(pageMeta(1).rubJuzId, 1);
    expect(pageMeta(1).rubInJuz, 1);

    // Page 62 starts in Juz 3, Rub 8 and transitions mid-page into Juz 4, Rub 1.
    expect(pageMeta(62).rubId, 24);
    expect(pageMeta(62).rubJuzId, 3);
    expect(pageMeta(62).rubInJuz, 8);

    // Page 77 is Juz 4, Rub 7 of 8.
    expect(pageMeta(77).rubId, 31);
    expect(pageMeta(77).rubJuzId, 4);
    expect(pageMeta(77).rubInJuz, 7);

    // Page 600 starts in Juz 30, Rub 7 of 8 (Rub 8 starts mid-page at 100:9).
    expect(pageMeta(600).rubId, 239);
    expect(pageMeta(600).rubJuzId, 30);
    expect(pageMeta(600).rubInJuz, 7);

    expect(pageMeta(604).rubId, 240);
    expect(pageMeta(604).rubJuzId, 30);
    expect(pageMeta(604).rubInJuz, 8);
  });

  test('rubMetadata has 240 entries with accurate juz, hizb, and page', () {
    expect(rubMetadata.length, 240);
    expect(rubMetadata.first.surah, 1);
    expect(rubMetadata.first.ayah, 1);
    expect(rubMetadata.first.startPage, 1);
    expect(rubMetadata.first.hizbId, 1);
    expect(rubMetadata.first.rubInHizb, 1);

    // Rub 2 (1/4 of Hizb 1) starts at Al-Baqarah 26 on page 5.
    expect(rubMetadata[1].surah, 2);
    expect(rubMetadata[1].ayah, 26);
    expect(rubMetadata[1].startPage, 5);
    expect(rubMetadata[1].rubInHizb, 2);

    // Rub 240 (last rub) starts at Al-Adiyat 9 on page 600.
    expect(rubMetadata.last.surah, 100);
    expect(rubMetadata.last.ayah, 9);
    expect(rubMetadata.last.startPage, 600);
    expect(rubMetadata.last.juzId, 30);
    expect(rubMetadata.last.hizbId, 60);
    expect(rubMetadata.last.rubInHizb, 4);
  });

  testWidgets('opens الربع tab in index, filters, and jumps to selected rub', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const IhkamApp(initialPageNumber: 1));
    await tester.pump();

    await tester.tap(find.textContaining('الفاتحة'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('الربع'));
    await tester.pumpAndSettle();

    expect(find.text('الجزء ١'), findsOneWidget);
    expect(find.textContaining('البقرة: ٢٦ - الصفحة ٥'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'الجزء 2');
    await tester.pumpAndSettle();

    expect(find.text('الجزء ٢'), findsOneWidget);
    expect(find.text('الجزء ١'), findsNothing);

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('البقرة: ٢٦ - الصفحة ٥'));
    await tester.pumpAndSettle();

    final page = tester.widget<MushafPage>(find.byType(MushafPage));
    expect(page.pageNumber, 5);
  });

  test('buildFlashcardPromptSpans includes previous ayah at start of ayah (Al-Baqarah 283)', () {
    final obs = MemorizationObservation.normalized(
      pageNumber: 49,
      a: const WordPosition(surah: 2, verse: 283, wordIndex: 1),
      b: const WordPosition(surah: 2, verse: 283, wordIndex: 2),
      type: ObservationType.mistake,
    );
    final spans = buildFlashcardPromptSpans(obs);
    // Should include '… ' + tail of Al-Baqarah 282 + prefix of 283 + '  [ • • • ]'.
    expect(spans.length, greaterThanOrEqualTo(4));
    expect((spans.first as TextSpan).text, '… ');
    expect((spans.last as TextSpan).text, '  [ • • • ]');
  });

  testWidgets('opens flashcards from drawer, reveals, and navigates cards', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await ObservationRepository.instance.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 2,
        a: const WordPosition(surah: 2, verse: 2, wordIndex: 1),
        b: const WordPosition(surah: 2, verse: 2, wordIndex: 2),
        type: ObservationType.hesitation,
        note: 'توقف في لا ريب',
      ),
    );
    await ObservationRepository.instance.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 1,
        a: const WordPosition(surah: 1, verse: 2, wordIndex: 0),
        b: const WordPosition(surah: 1, verse: 2, wordIndex: 1),
        type: ObservationType.mistake,
        note: 'الحمد لله',
      ),
    );

    await tester.pumpWidget(const IhkamApp(initialPageNumber: 1));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('بطاقات المراجعة'),
      150,
      scrollable: find.descendant(
        of: find.byType(Drawer),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.text('بطاقات المراجعة'));
    await tester.pumpAndSettle();

    expect(find.text('بطاقات المراجعة'), findsOneWidget);
    expect(find.text('١ / ٢'), findsOneWidget);
    expect(find.text('إظهار الإجابة'), findsOneWidget);

    // Reveal answer.
    await tester.tap(find.text('إظهار الإجابة'));
    await tester.pumpAndSettle();
    expect(find.text('إخفاء الإجابة'), findsOneWidget);

    // Navigate to next card and back.
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.text('٢ / ٢'), findsOneWidget);
    expect(find.text('إظهار الإجابة'), findsOneWidget);

    await tester.tap(find.text('السابق'));
    await tester.pumpAndSettle();
    expect(find.text('١ / ٢'), findsOneWidget);
  });

  testWidgets('tapping an ayah opens 4-tab ayah modal and ignores non-ayah area', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await ObservationRepository.instance.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 1,
        a: const WordPosition(surah: 1, verse: 1, wordIndex: 0),
        b: const WordPosition(surah: 1, verse: 7, wordIndex: 0),
        type: ObservationType.mistake,
        note: 'ملاحظة ممتدة',
      ),
    );

    await tester.pumpWidget(const IhkamApp(initialPageNumber: 1));
    await tester.pumpAndSettle();

    final mushafRichText = find.descendant(
      of: find.byType(MushafPage),
      matching: find.byType(RichText),
    );
    final textRect = tester.getRect(mushafRichText.first);

    // Tapping empty spacer above Al-Fatihah should not open the ayah modal.
    await tester.tapAt(textRect.topLeft + const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('التفسير'), findsNothing);

    // Tapping on an ayah word opens the 4-tab ayah modal.
    final paragraph = tester.renderObject<RenderParagraph>(mushafRichText.first);
    final wordBoxes = paragraph.getBoxesForSelection(
      const TextSelection(baseOffset: 2, extentOffset: 3),
    );
    expect(wordBoxes, isNotEmpty);
    final wordGlobalCenter = paragraph.localToGlobal(wordBoxes.first.toRect().center);

    await tester.tapAt(wordGlobalCenter);
    await tester.pumpAndSettle();

    expect(find.text('مواضع الإحكام'), findsOneWidget);
    expect(find.text('التفسير'), findsOneWidget);
    expect(find.text('المتشابهات'), findsOneWidget);
    expect(find.text('التدبر'), findsOneWidget);
    expect(find.text('ملاحظة ممتدة'), findsOneWidget);

    await tester.tap(find.text('التفسير'));
    await tester.pumpAndSettle();
    expect(find.text('التفسير الميسر'), findsOneWidget);
  });

  testWidgets('editing or deleting observation from ayah modal refreshes list', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await ObservationRepository.instance.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 1,
        a: const WordPosition(surah: 1, verse: 1, wordIndex: 0),
        b: const WordPosition(surah: 1, verse: 7, wordIndex: 0),
        type: ObservationType.mistake,
        note: 'ملاحظة قابلة للتعديل',
      ),
    );

    await tester.pumpWidget(const IhkamApp(initialPageNumber: 1));
    await tester.pumpAndSettle();

    final mushafRichText = find.descendant(
      of: find.byType(MushafPage),
      matching: find.byType(RichText),
    );
    final paragraph = tester.renderObject<RenderParagraph>(mushafRichText.first);
    final wordBoxes = paragraph.getBoxesForSelection(
      const TextSelection(baseOffset: 2, extentOffset: 3),
    );
    expect(wordBoxes, isNotEmpty);
    final wordGlobalCenter = paragraph.localToGlobal(wordBoxes.first.toRect().center);

    await tester.tapAt(wordGlobalCenter);
    await tester.pumpAndSettle();

    // Tap the observation card to open ObservationActionSheet.
    await tester.tap(find.text('ملاحظة قابلة للتعديل'));
    await tester.pumpAndSettle();
    expect(find.text('حفظ الملاحظة'), findsOneWidget);

    // Change type to hesitation; action sheet closes and ayah modal refreshes.
    await tester.tap(find.text('تردد'));
    await tester.pumpAndSettle();
    expect(find.text('حفظ الملاحظة'), findsNothing);
    expect(find.text('تردد'), findsOneWidget);

    // Re-open action sheet and delete the observation.
    await tester.tap(find.text('ملاحظة قابلة للتعديل'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.delete_outline).last);
    await tester.pumpAndSettle();

    expect(find.text('ملاحظة قابلة للتعديل'), findsNothing);
    expect(
      find.textContaining('لا توجد مواضع إحكام مسجلة في هذه الآية'),
      findsOneWidget,
    );
  });

  test('TadabburRepository saves, updates, and deletes ayah notes', () async {
    expect(await TadabburRepository.instance.getForAyah(2, 255), isNull);

    await TadabburRepository.instance.saveForAyah(
      surah: 2,
      verse: 255,
      note: 'آية الكرسي',
    );
    var loaded = await TadabburRepository.instance.getForAyah(2, 255);
    expect(loaded?.note, 'آية الكرسي');

    await TadabburRepository.instance.saveForAyah(
      surah: 2,
      verse: 255,
      note: 'تحديث التدبر',
    );
    loaded = await TadabburRepository.instance.getForAyah(2, 255);
    expect(loaded?.note, 'تحديث التدبر');

    await TadabburRepository.instance.saveForAyah(
      surah: 2,
      verse: 255,
      note: '   ',
    );
    expect(await TadabburRepository.instance.getForAyah(2, 255), isNull);
  });

  testWidgets('Tadabbur tab saves, reloads, and deletes ayah reflection', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const IhkamApp(initialPageNumber: 1));
    await tester.pumpAndSettle();

    final mushafRichText = find.descendant(
      of: find.byType(MushafPage),
      matching: find.byType(RichText),
    );
    final paragraph = tester.renderObject<RenderParagraph>(mushafRichText.first);
    final wordBoxes = paragraph.getBoxesForSelection(
      const TextSelection(baseOffset: 2, extentOffset: 3),
    );
    final wordGlobalCenter = paragraph.localToGlobal(wordBoxes.first.toRect().center);

    await tester.tapAt(wordGlobalCenter);
    await tester.pumpAndSettle();

    await tester.tap(find.text('التدبر'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'تأمل في الفاتحة');
    await tester.tap(find.text('حفظ التدبر'));
    await tester.pumpAndSettle();

    expect(find.text('تم الحفظ'), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);

    // Close and re-open the ayah modal to verify persistence.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.tapAt(wordGlobalCenter);
    await tester.pumpAndSettle();
    await tester.tap(find.text('التدبر'));
    await tester.pumpAndSettle();

    expect(find.text('تأمل في الفاتحة'), findsOneWidget);

    // Delete the Tadabbur note.
    await tester.tap(find.byIcon(Icons.delete_outline).last);
    await tester.pumpAndSettle();
    expect(find.text('تأمل في الفاتحة'), findsNothing);
    expect(find.byIcon(Icons.delete_outline), findsNothing);
  });

  testWidgets('opens التدبر from sidebar drawer, filters by surah, and jumps to page', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await TadabburRepository.instance.saveForAyah(
      surah: 1,
      verse: 2,
      note: 'تدبر في الفاتحة',
    );
    await TadabburRepository.instance.saveForAyah(
      surah: 2,
      verse: 255,
      note: 'تدبر في آية الكرسي',
    );

    await tester.pumpWidget(const IhkamApp(initialPageNumber: 1));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('التدبر'));
    await tester.pumpAndSettle();

    expect(find.text('تدبر في الفاتحة'), findsOneWidget);
    expect(find.text('تدبر في آية الكرسي'), findsOneWidget);

    // Filter by Surah Al-Baqarah.
    await tester.tap(find.text('السورة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('٢. البقرة'));
    await tester.pumpAndSettle();

    expect(find.text('تدبر في الفاتحة'), findsNothing);
    expect(find.text('تدبر في آية الكرسي'), findsOneWidget);

    // Tap the card to jump to Al-Baqarah 255 (page 42) and open its Tadabbur tab.
    await tester.tap(find.text('تدبر في آية الكرسي'));
    await tester.pumpAndSettle();

    final page = tester.widget<MushafPage>(find.byType(MushafPage));
    expect(page.pageNumber, 42);
    expect(find.text('حفظ التدبر'), findsOneWidget);
    expect(find.text('تدبر في آية الكرسي'), findsOneWidget);
  });

  test('MutashabihatRepository parses QUL phrases and converts 1-based ranges', () async {
    final repo = MutashabihatRepository.withMaps(
      phrases: {
        '859': {
          'surahs': 5,
          'ayahs': 11,
          'count': 13,
          'ayah': {
            '2:190': [
              [1, 4],
            ],
            '2:244': [
              [1, 4],
            ],
            '3:13': [
              [9, 12],
            ],
          },
        },
      },
      phraseVerses: {
        '2:190': [859],
      },
    );

    final results = await repo.getForAyah(2, 190);
    expect(results, hasLength(1));
    final phrase = results.first;
    expect(phrase.surahCount, 5);
    expect(phrase.ayahCount, 11);
    expect(phrase.currentAyahRanges.first.start, 0);
    expect(phrase.currentAyahRanges.first.end, 3);
    expect(phrase.matches.map((m) => '${m.surah}:${m.verse}'), ['2:244', '3:13']);
    expect(phrase.matches.last.ranges.first.start, 8);
    expect(phrase.matches.last.ranges.first.end, 11);

    expect(await repo.getForAyah(1, 1), isEmpty);
  });

  testWidgets('AyahMutashabihatTab renders matches and returns target page on tap', (
    tester,
  ) async {
    final repo = MutashabihatRepository.withMaps(
      phrases: {
        '859': {
          'surahs': 2,
          'ayahs': 2,
          'count': 2,
          'ayah': {
            '2:190': [
              [1, 4],
            ],
            '2:255': [
              [1, 3],
            ],
          },
        },
      },
      phraseVerses: {
        '2:190': [859],
      },
    );

    ({int pageNumber, int surah, int verse})? poppedTarget;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                poppedTarget = await showModalBottomSheet<
                    ({int pageNumber, int surah, int verse})>(
                  context: context,
                  builder: (_) => Directionality(
                    textDirection: TextDirection.rtl,
                    child: AyahMutashabihatTab(
                      surah: 2,
                      verse: 190,
                      repository: repo,
                    ),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('٢ آيات • ٢ سور'), findsOneWidget);
    expect(find.text('البقرة • آية ٢٥٥'), findsOneWidget);

    await tester.tap(find.text('البقرة • آية ٢٥٥'));
    await tester.pumpAndSettle();

    expect(poppedTarget, (pageNumber: 42, surah: 2, verse: 255));
  });

  test('MutashabihatRepository loads bundled QUL assets for 2:190', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final phrases = await MutashabihatRepository.instance.getForAyah(2, 190);
    expect(phrases, isNotEmpty);
    expect(phrases.first.matches, isNotEmpty);
  });

  test('mapUthmaniWordRangesToQcfGlyphRanges accounts for waqf and Hizb glyphs', () {
    // 2:7 has 12 Uthmani words and 2 waqf marks (after words 6 and 9) -> 14 QCF glyphs.
    final glyphs27 = extractQcfGlyphs(2, 7);
    final mapped27 = mapUthmaniWordRangesToQcfGlyphRanges(
      surah: 2,
      verse: 7,
      glyphCount: glyphs27.length,
      wordRanges: const [WordIndexRange(9, 11)],
    );
    expect(mapped27.single.start, 11);
    expect(mapped27.single.end, 13);

    // 2:10 has 12 Uthmani words and 1 waqf mark (after word 6) -> 13 QCF glyphs.
    final glyphs210 = extractQcfGlyphs(2, 10);
    final mapped210 = mapUthmaniWordRangesToQcfGlyphRanges(
      surah: 2,
      verse: 10,
      glyphCount: glyphs210.length,
      wordRanges: const [WordIndexRange(6, 8)],
    );
    expect(mapped210.single.start, 7);
    expect(mapped210.single.end, 9);

    // 2:26 starts with Rub el Hizb (۞), shifting word 0 to glyph 1.
    final glyphs226 = extractQcfGlyphs(2, 26);
    final mapped226 = mapUthmaniWordRangesToQcfGlyphRanges(
      surah: 2,
      verse: 26,
      glyphCount: glyphs226.length,
      wordRanges: const [WordIndexRange(0, 1)],
    );
    expect(mapped226.single.start, 1);
    expect(mapped226.single.end, 2);
  });

  test('MutashabihatRepository.getAll loads all bundled phrases', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final all = await MutashabihatRepository.instance.getAll();
    expect(all, hasLength(814));
    expect(all.first.matches, isNotEmpty);
    expect(all.first.normalizedSearchText, isNotEmpty);
  });

  testWidgets('opens المتشابهات from sidebar, filters by surah, opens occurrences, and jumps', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const IhkamApp(initialPageNumber: 1));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('المتشابهات'));
    await tester.pumpAndSettle();

    // Filter to shared phrases and Surah Al-Baqarah.
    await tester.tap(find.text('العبارات المشتركة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('السورة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('٢. البقرة'));
    await tester.pumpAndSettle();

    // Tap the first phrase card to open its occurrences bottom sheet.
    await tester.tap(
      find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(InkWell),
          )
          .first,
    );
    await tester.pumpAndSettle();

    // Tap the first matching ayah in Al-Baqarah inside the bottom sheet.
    final baqarahAyah = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.textContaining('البقرة • آية'),
    );
    expect(baqarahAyah, findsWidgets);
    await tester.tap(baqarahAyah.first);
    await tester.pumpAndSettle();

    expect(find.byType(MushafPage), findsOneWidget);
    expect(find.byType(TabBar), findsOneWidget);
    expect(find.text('الموضع الأول'), findsOneWidget);
  });

  testWidgets('MutashabihatListPage sorts by mushaf order and most repeated', (
    tester,
  ) async {
    final repo = MutashabihatRepository.withMaps(
      phrases: {
        'later_frequent': {
          'surahs': 10,
          'ayahs': 20,
          'count': 25,
          'source': {'key': '3:1', 'from': 1, 'to': 1},
          'ayah': {
            '3:1': [
              [1, 1],
            ],
            '4:1': [
              [1, 1],
            ],
          },
        },
        'earlier_rare': {
          'surahs': 2,
          'ayahs': 2,
          'count': 2,
          'source': {'key': '5:1', 'from': 1, 'to': 1},
          'ayah': {
            // Earliest appearance is 2:1 even though source is 5:1.
            '2:1': [
              [1, 1],
            ],
            '5:1': [
              [1, 1],
            ],
          },
        },
      },
      phraseVerses: const {},
    );

    await tester.pumpWidget(
      MaterialApp(home: MutashabihatListPage(repository: repo)),
    );
    await tester.pumpAndSettle();

    // Default sort is mushafOrder by first appearance (2:1 < 3:1).
    var cards = tester.widgetList<Text>(
      find.descendant(
        of: find.byType(ListView),
        matching: find.textContaining('آيات •'),
      ),
    ).toList();
    expect(cards[0].data, '٢ آيات • ٢ سور');
    expect(cards[1].data, '٢٠ آيات • ١٠ سور');

    // Switch to mostRepeated.
    await tester.tap(find.text('الأكثر تكراراً'));
    await tester.pumpAndSettle();

    cards = tester.widgetList<Text>(
      find.descendant(
        of: find.byType(ListView),
        matching: find.textContaining('آيات •'),
      ),
    ).toList();
    expect(cards[0].data, '٢٠ آيات • ١٠ سور');
    expect(cards[1].data, '٢ آيات • ٢ سور');
  });

  testWidgets('AyahMutashabihatTab caps preview at 3 matches and expands on tap', (
    tester,
  ) async {
    final repo = MutashabihatRepository.withMaps(
      phrases: {
        'p1': {
          'surahs': 5,
          'ayahs': 6,
          'count': 6,
          'ayah': {
            '2:190': [
              [1, 2],
            ],
            '2:244': [
              [1, 2],
            ],
            '3:13': [
              [1, 2],
            ],
            '4:76': [
              [1, 2],
            ],
            '5:35': [
              [1, 2],
            ],
            '9:14': [
              [1, 2],
            ],
          },
        },
      },
      phraseVerses: {
        '2:190': ['p1'],
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: AyahMutashabihatTab(
              surah: 2,
              verse: 190,
              repository: repo,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // First 3 matches shown; 4th and 5th hidden behind "عرض الكل (٥)".
    expect(find.text('الموضع الأول'), findsOneWidget);
    expect(find.text('البقرة • آية ٢٤٤'), findsOneWidget);
    expect(find.text('آل عمران • آية ١٣'), findsOneWidget);
    expect(find.text('النساء • آية ٧٦'), findsOneWidget);
    expect(find.text('المائدة • آية ٣٥'), findsNothing);
    expect(find.text('عرض الكل (٥)'), findsOneWidget);

    await tester.tap(find.text('عرض الكل (٥)'));
    await tester.pumpAndSettle();

    expect(find.text('المائدة • آية ٣٥'), findsOneWidget);
    expect(find.text('التوبة • آية ١٤'), findsOneWidget);
    expect(find.text('عرض أقل'), findsOneWidget);
  });

  test('MutashabihatRepository.getSimilarAyahs loads bundled similar_ayahs.json', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final similar = await MutashabihatRepository.instance.getSimilarAyahs(2, 3);
    expect(similar, isNotEmpty);
    expect(similar.first.surah, 42);
    expect(similar.first.verse, 38);
    expect(similar.first.score, 52);
    expect(similar.first.matchedRanges, isNotEmpty);
  });

  testWidgets('AyahMutashabihatTab displays phrases and similar ayahs in one tab', (
    tester,
  ) async {
    final repo = MutashabihatRepository.withMaps(
      phrases: {
        'p1': {
          'surahs': 2,
          'ayahs': 2,
          'count': 2,
          'ayah': {
            '2:3': [[1, 2]],
            '2:4': [[1, 2]],
          },
        },
      },
      phraseVerses: {
        '2:3': ['p1'],
      },
      similarAyahs: {
        '2:3': [
          {
            'key': '8:3',
            'surah': 8,
            'verse': 3,
            'sources': ['qul_similar', 'huffaz'],
            'score': 63,
            'coveragePct': 83,
            'matchedRanges': [[2, 6]],
          },
        ],
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: AyahMutashabihatTab(
              surah: 2,
              verse: 3,
              repository: repo,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('الموضع الأول'), findsOneWidget);
    expect(find.text('البقرة • آية ٤'), findsOneWidget);
    expect(find.text('آيات قريبة ومواضع التباس'), findsOneWidget);
    expect(find.text('الأنفال • آية ٣'), findsOneWidget);
  });

  test('MutashabihatRepository.getAllSimilarAyahs loads bundled similar_ayahs.json', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final groups = await MutashabihatRepository.instance.getAllSimilarAyahs();
    expect(groups, hasLength(1570));
    expect(groups.first.matches, isNotEmpty);
  });

  testWidgets('MutashabihatListPage shows and filters both phrases and similar ayahs', (
    tester,
  ) async {
    final repo = MutashabihatRepository.withMaps(
      phrases: {
        'p1': {
          'surahs': 2,
          'ayahs': 2,
          'count': 2,
          'source': {'key': '2:3', 'from': 1, 'to': 2},
          'ayah': {
            '2:3': [[1, 2]],
            '2:4': [[1, 2]],
          },
        },
      },
      phraseVerses: {
        '2:3': ['p1'],
      },
      similarAyahs: {
        '42:38': [
          {
            'key': '2:3',
            'surah': 2,
            'verse': 3,
            'sources': ['qul_similar', 'huffaz'],
            'score': 52,
            'coveragePct': 45,
            'matchedRanges': [[1, 2]],
          },
        ],
      },
    );

    await tester.pumpWidget(
      MaterialApp(home: MutashabihatListPage(repository: repo)),
    );
    await tester.pumpAndSettle();

    expect(find.text('٢ آيات • ٢ سور'), findsOneWidget);
    expect(find.text('١ آيات قريبة'), findsOneWidget);
    expect(find.text('الشورى • آية ٣٨'), findsOneWidget);

    await tester.ensureVisible(find.text('آيات قريبة'));
    await tester.tap(find.text('آيات قريبة'));
    await tester.pumpAndSettle();

    expect(find.text('٢ آيات • ٢ سور'), findsNothing);
    expect(find.text('١ آيات قريبة'), findsOneWidget);

    await tester.ensureVisible(find.text('العبارات المشتركة'));
    await tester.tap(find.text('العبارات المشتركة'));
    await tester.pumpAndSettle();

    expect(find.text('٢ آيات • ٢ سور'), findsOneWidget);
    expect(find.text('١ آيات قريبة'), findsNothing);
  });

  testWidgets('opens AboutPage from bottom of sidebar drawer', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const IhkamApp(initialPageNumber: 1));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();

    final aboutItem = find.text('عن التطبيق');
    expect(aboutItem, findsOneWidget);

    await tester.tap(aboutItem);
    await tester.pumpAndSettle();

    expect(find.text('المصادر وحقوق الاستخدام'), findsOneWidget);
    expect(find.textContaining('qcf_quran'), findsOneWidget);
    expect(find.textContaining('Mutashabihat ul Quran'), findsOneWidget);
  });

  test('BookmarkRepository supports multiple page bookmarks and labels', () async {
    final repo = BookmarkRepository.instance;

    expect(await repo.getAll(), isEmpty);
    expect(await repo.toggle(15), isTrue);
    expect(await repo.toggle(282), isTrue);
    expect(await repo.isBookmarked(15), isTrue);
    expect(await repo.isBookmarked(282), isTrue);

    await repo.save(pageNumber: 282, label: 'ورد المساء');
    final all = await repo.getAll();
    expect(all.length, 2);
    expect(all.first.pageNumber, 282);
    expect(all.first.label, 'ورد المساء');

    expect(await repo.toggle(15), isFalse);
    expect(await repo.getAllPageNumbers(), {282});
  });

  testWidgets('toggles bookmark on page and jumps from sidebar BookmarksPage',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repo = BookmarkRepository.instance;
    await repo.save(pageNumber: 42, label: 'سورة آل عمران');

    await tester.pumpWidget(const IhkamApp(initialPageNumber: 1));
    await tester.pumpAndSettle();

    // Bookmark page 1 via top HUD.
    expect(find.byTooltip('إضافة علامة'), findsOneWidget);
    expect(find.byIcon(Icons.bookmark), findsNothing);
    await tester.tap(find.byTooltip('إضافة علامة'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.bookmark), findsOneWidget);
    expect(find.byTooltip('إزالة العلامة'), findsOneWidget);

    // Open sidebar drawer and navigate to BookmarksPage.
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('العلامات المرجعية'));
    await tester.pumpAndSettle();

    expect(find.text('العلامات المرجعية'), findsOneWidget);
    expect(find.text('سورة آل عمران'), findsOneWidget);
    expect(find.text('سورة الفاتحة'), findsOneWidget);

    // Tap the page 42 bookmark to jump there.
    await tester.tap(find.text('سورة آل عمران'));
    await tester.pumpAndSettle();

    final page = tester.widget<MushafPage>(find.byType(MushafPage));
    expect(page.pageNumber, 42);
    // Page 42 is also bookmarked, so HUD shows filled bookmark icon.
    expect(find.byIcon(Icons.bookmark), findsOneWidget);
  });

  testWidgets('edits bookmark label in BookmarksPage without disposal error',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repo = BookmarkRepository.instance;
    await repo.save(pageNumber: 10);

    await tester.pumpWidget(const IhkamApp(initialPageNumber: 1));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('العلامات المرجعية'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'ورد الفجر');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    expect(find.text('ورد الفجر'), findsOneWidget);
  });

  testWidgets(
      'MushafTopHud spread bookmark shows page direction, Juz numbers, and bookmark ribbon',
      (tester) async {
    Widget buildHud({required int pageNumber, required bool isBookmarked}) {
      return MaterialApp(
        theme: ThemeData(extensions: const [AppPalette.parchment]),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: MushafTopHud(
              pageNumber: pageNumber,
              surahLabel: '٩ التوبة',
              pageLabel: '$pageNumber',
              juzLabel: 'الجزء ١٠',
              isBookmarked: isBookmarked,
              onOpenSettings: () {},
              onToggleBookmark: () {},
              onOpenIndex: (_) {},
            ),
          ),
        ),
      );
    }

    // Page 194 is even (left page) and 13th page of Juz 10; facing page 193 is 12th on the right.
    await tester.pumpWidget(buildHud(pageNumber: 194, isBookmarked: false));
    expect(find.text('١٣'), findsOneWidget);
    expect(find.text('١٢'), findsOneWidget);
    expect(
      tester.getCenter(find.text('١٣')).dx,
      lessThan(tester.getCenter(find.text('١٢')).dx),
    );
    expect(find.byIcon(Icons.bookmark), findsNothing);

    // Bookmarked state shows the bookmark ribbon icon.
    await tester.pumpWidget(buildHud(pageNumber: 194, isBookmarked: true));
    expect(find.byIcon(Icons.bookmark), findsOneWidget);

    // Page 201 is the last page of Juz 10 (20), and page 202 is the first page of Juz 11 (1).
    await tester.pumpWidget(buildHud(pageNumber: 201, isBookmarked: false));
    expect(find.text('٢٠'), findsOneWidget);

    await tester.pumpWidget(buildHud(pageNumber: 202, isBookmarked: false));
    expect(find.text('١'), findsOneWidget);
    expect(find.text('٢'), findsNothing);
  });

  test('ObservationRepository manages named many-to-many Mutashabihat groups', () async {
    final db = AppDatabase.withPath(inMemoryDatabasePath);
    final repo = ObservationRepository(() => db);

    final a = await repo.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 6,
        a: const WordPosition(surah: 2, verse: 35, wordIndex: 0),
        b: const WordPosition(surah: 2, verse: 35, wordIndex: 2),
        type: ObservationType.mutashabihat,
        note: 'وقلنا يا آدم',
      ),
    );
    final b = await repo.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 152,
        a: const WordPosition(surah: 7, verse: 19, wordIndex: 0),
        b: const WordPosition(surah: 7, verse: 19, wordIndex: 2),
        type: ObservationType.mutashabihat,
        note: 'ويا آدم',
      ),
    );
    final c = await repo.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 9,
        a: const WordPosition(surah: 2, verse: 58, wordIndex: 0),
        b: const WordPosition(surah: 2, verse: 58, wordIndex: 2),
        type: ObservationType.mutashabihat,
      ),
    );

    final g1 = await repo.createMutashabihatGroup(
      name: 'إسكان آدم',
      initialObservationId: a.id!,
    );
    final g2 = await repo.createMutashabihatGroup(
      name: 'مواضع البقرة',
      initialObservationId: a.id!,
    );
    await repo.addObservationToGroup(g1.id, b.id!);
    await repo.addObservationToGroup(g2.id, c.id!);

    // Observation `a` belongs to both groups simultaneously.
    final aGroupIds = await repo.getGroupIdsForObservation(a.id!);
    expect(aGroupIds, {g1.id, g2.id});

    await repo.renameMutashabihatGroup(g1.id, 'آدم والجنة');
    var groups = await repo.getAllMutashabihatGroups();
    expect(groups, hasLength(2));
    expect(groups.firstWhere((g) => g.id == g1.id).name, 'آدم والجنة');

    // Removing the only remaining member deletes the empty group cleanly.
    await repo.removeObservationFromGroup(g2.id, a.id!);
    await repo.removeObservationFromGroup(g2.id, c.id!);
    groups = await repo.getAllMutashabihatGroups();
    expect(groups.map((g) => g.id), [g1.id]);

    // Deleting observations removes them from groups and cleans up empty groups.
    await repo.deleteObservation(a.id!);
    await repo.deleteObservation(b.id!);
    groups = await repo.getAllMutashabihatGroups();
    expect(groups, isEmpty);

    await db.close();
  });

  testWidgets('AyahMutashabihatTab displays named personal Mutashabihat groups', (
    tester,
  ) async {
    final db = AppDatabase.withPath(inMemoryDatabasePath);
    final obsRepo = ObservationRepository(() => db);
    final a = await obsRepo.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 6,
        a: const WordPosition(surah: 2, verse: 35, wordIndex: 0),
        b: const WordPosition(surah: 2, verse: 35, wordIndex: 2),
        type: ObservationType.mutashabihat,
        note: 'البقرة فيها وقلنا',
      ),
    );
    final b = await obsRepo.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 152,
        a: const WordPosition(surah: 7, verse: 19, wordIndex: 0),
        b: const WordPosition(surah: 7, verse: 19, wordIndex: 2),
        type: ObservationType.mutashabihat,
        note: 'الأعراف بلا قلنا',
      ),
    );
    final group = await obsRepo.createMutashabihatGroup(
      name: 'إسكان آدم الجنة',
      initialObservationId: a.id!,
    );
    await obsRepo.addObservationToGroup(group.id, b.id!);

    final emptyMutRepo = MutashabihatRepository.withMaps(
      phrases: const {},
      phraseVerses: const {},
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: AyahMutashabihatTab(
              surah: 2,
              verse: 35,
              repository: emptyMutRepo,
              observationRepository: obsRepo,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('إسكان آدم الجنة'), findsOneWidget);
    expect(find.text('الأعراف • آية ١٩'), findsOneWidget);
    expect(find.text('الأعراف بلا قلنا'), findsOneWidget);

    await db.close();
  });

  testWidgets('MutashabihatListPage displays named personal Mutashabihat groups', (
    tester,
  ) async {
    final db = AppDatabase.withPath(inMemoryDatabasePath);
    final obsRepo = ObservationRepository(() => db);
    final a = await obsRepo.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 6,
        a: const WordPosition(surah: 2, verse: 35, wordIndex: 0),
        b: const WordPosition(surah: 2, verse: 35, wordIndex: 2),
        type: ObservationType.mutashabihat,
        note: 'البقرة والأعراف',
      ),
    );
    final b = await obsRepo.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 152,
        a: const WordPosition(surah: 7, verse: 19, wordIndex: 0),
        b: const WordPosition(surah: 7, verse: 19, wordIndex: 2),
        type: ObservationType.mutashabihat,
      ),
    );
    final group = await obsRepo.createMutashabihatGroup(
      name: 'قصة آدم',
      initialObservationId: a.id!,
    );
    await obsRepo.addObservationToGroup(group.id, b.id!);

    // Ungrouped observation earlier in Mushaf order should appear AFTER grouped items.
    await obsRepo.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 2,
        a: const WordPosition(surah: 2, verse: 1, wordIndex: 0),
        b: const WordPosition(surah: 2, verse: 1, wordIndex: 0),
        type: ObservationType.mutashabihat,
        note: 'موضع غير مصنف',
      ),
    );

    final emptyMutRepo = MutashabihatRepository.withMaps(
      phrases: const {},
      phraseVerses: const {},
    );

    await tester.pumpWidget(
      MaterialApp(
        home: MutashabihatListPage(
          repository: emptyMutRepo,
          observationRepository: obsRepo,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('متشابهاتي'), findsOneWidget);
    expect(find.text('قصة آدم'), findsOneWidget);
    expect(find.text('٢ مواضع • ٢ سور'), findsOneWidget);
    expect(find.text('بدون مجموعة'), findsOneWidget);
    expect(find.text('موضع غير مصنف'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('قصة آدم')).dy,
      lessThan(tester.getTopLeft(find.text('بدون مجموعة')).dy),
    );

    await tester.tap(find.text('قصة آدم'));
    await tester.pumpAndSettle();

    expect(find.text('الأعراف • آية ١٩'), findsOneWidget);

    await db.close();
  });

  test('Observation lifecycle tracks repeatCount, mastery, and color grades',
      () async {
    final obsRepo = ObservationRepository.instance;
    final created = await obsRepo.insertObservation(
      MemorizationObservation.normalized(
        pageNumber: 3,
        a: const WordPosition(surah: 2, verse: 6, wordIndex: 0),
        b: const WordPosition(surah: 2, verse: 6, wordIndex: 2),
        type: ObservationType.mistake,
      ),
    );
    expect(created.repeatCount, 1);
    expect(created.isMastered, isFalse);

    // Predefined color grades increase opacity with repeatCount.
    final c1 = ObservationType.mistake.gradedMarkerColor(1);
    final c2 = ObservationType.mistake.gradedMarkerColor(2);
    final c3 = ObservationType.mistake.gradedMarkerColor(3);
    final c5 = ObservationType.mistake.gradedMarkerColor(5);
    expect(c1.a, lessThan(c2.a));
    expect(c2.a, lessThan(c3.a));
    expect(c3.a, lessThan(c5.a));

    // Mark mastered, then verify AnalyticsRepository counts it.
    await obsRepo.setMastered(created.id!, true);
    var loaded = (await obsRepo.getObservationsForPage(3)).single;
    expect(loaded.isMastered, isTrue);

    final summary = await AnalyticsRepository.instance.loadSummary();
    expect(summary.totalObservations, 1);
    expect(summary.masteredCount, 1);
    expect(summary.mostRepeated, isEmpty);

    final activeOnlyBefore = await AnalyticsRepository.instance.loadSummary(
      activeOnly: true,
    );
    expect(activeOnlyBefore.surahStats, isEmpty);

    // Incrementing repeatCount reactivates mastered observation.
    final nextCount = await obsRepo.incrementRepeatCount(created.id!);
    expect(nextCount, 2);
    loaded = (await obsRepo.getObservationsForPage(3)).single;
    expect(loaded.repeatCount, 2);
    expect(loaded.isMastered, isFalse);

    final afterRepeat = await AnalyticsRepository.instance.loadSummary(
      activeOnly: true,
    );
    expect(afterRepeat.mostRepeated, hasLength(1));
    expect(afterRepeat.mostRepeated.first.repeatCount, 2);
    expect(afterRepeat.surahStats, hasLength(1));
  });

  test(
      'Sessions and Daily Log track global observations without duplicating or isolating',
      () async {
    SharedPreferences.setMockInitialValues({});
    final controller = MushafObservationController();
    await controller.loadPage(3);

    // 1. Create a global observation outside any session.
    await controller.createObservation(
      3,
      const WordPosition(surah: 2, verse: 6, wordIndex: 0),
      const WordPosition(surah: 2, verse: 6, wordIndex: 1),
      ObservationType.mistake,
      'خطأ قديم',
    );
    final globalObs = controller.observationsForPage(3).single;

    // 2. Start a named session and repeat the old global observation + add a new one.
    final session = await controller.startSession(
      name: 'مراجعة البقرة',
      startSurah: 2,
      endSurah: 2,
    );
    expect(controller.activeSession?.id, session.id);

    // By default while a session is active, Mushaf shows only observations touched in this session.
    expect(controller.filterToActiveSession, isTrue);
    expect(controller.observationsForPage(3), hasLength(0));

    await controller.incrementRepeatCount(globalObs);
    await controller.createObservation(
      3,
      const WordPosition(surah: 2, verse: 8, wordIndex: 0),
      const WordPosition(surah: 2, verse: 8, wordIndex: 2),
      ObservationType.hesitation,
      null,
    );

    // Both observations were touched in this session, so both appear.
    expect(controller.observationsForPage(3), hasLength(2));

    // Toggling filterToActiveSession off shows all global observations.
    controller.setFilterToActiveSession(false);
    expect(controller.observationsForPage(3), hasLength(2));

    // Session summary reflects both events (1 repeated + 1 created).
    final summary = await SessionRepository.instance.getSessionSummary(session);
    expect(summary.createdCount, 1);
    expect(summary.repeatedCount, 1);
    expect(summary.totalEvents, 2);

    // Daily log automatically groups all 3 events under today's date.
    final daily = await SessionRepository.instance.getDailyLog();
    expect(daily, hasLength(1));
    expect(daily.first.createdCount, 2);
    expect(daily.first.repeatedCount, 1);

    await controller.endActiveSession();
    expect(controller.activeSession, isNull);
    expect(controller.observationsForPage(3), hasLength(2));

    // Reopening the session restores it as active with filterToActiveSession = true.
    await SessionRepository.instance.reopenSession(session.id);
    await controller.loadActiveSession();
    expect(controller.activeSession?.id, session.id);
    expect(controller.filterToActiveSession, isTrue);
    expect(controller.observationsForPage(3), hasLength(2));
    controller.dispose();
  });

  test('Self-test session mode reveals ayahs one by one and resets page',
      () async {
    SharedPreferences.setMockInitialValues({});
    final controller = MushafObservationController();

    final session = await controller.startSession(
      name: 'تسميع ذاتي',
      mode: SessionMode.selfTest,
      startSurah: 1,
      endSurah: 1,
    );
    expect(session.mode, SessionMode.selfTest);
    expect(controller.isSelfTestActive, isTrue);
    expect(controller.isAyahRevealed(1, 1), isFalse);

    // Page 1 has Al-Fatiha ayahs 1..7.
    for (var v = 1; v <= 7; v++) {
      expect(controller.revealNextAyahForPage(1), isTrue);
      expect(controller.isAyahRevealed(1, v), isTrue);
    }
    // All ayahs on page 1 are now revealed.
    expect(controller.revealNextAyahForPage(1), isFalse);

    // Hide page 1 again.
    controller.hidePageAyahs(1);
    expect(controller.isAyahRevealed(1, 1), isFalse);

    // Switch active session to partner mode -> all ayahs become visible.
    await controller.setActiveSessionMode(SessionMode.partner);
    expect(controller.isSelfTestActive, isFalse);
    expect(controller.isAyahRevealed(1, 1), isTrue);

    // Edit active session (name, mode, and surah range).
    await controller.updateActiveSession(
      name: 'مراجعة الفاتحة والبقرة',
      mode: SessionMode.selfTest,
      startSurah: 1,
      endSurah: 2,
    );
    expect(controller.activeSession?.name, 'مراجعة الفاتحة والبقرة');
    expect(controller.activeSession?.endSurah, 2);
    expect(controller.isSelfTestActive, isTrue);

    await controller.endActiveSession();
    controller.dispose();
  });

  testWidgets('opens الفهرس from sidebar drawer and jumps to selected surah',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const IhkamApp(initialPageNumber: 1));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();

    await tester.tap(find.text('الفهرس'));
    await tester.pumpAndSettle();

    expect(find.text('الفهرس'), findsOneWidget);
    expect(find.text('السورة'), findsWidgets);
  });

  testWidgets('plays product tour from sidebar drawer and persists completion',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const IhkamApp(initialPageNumber: 1));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('جولة تعريفية'));
    await tester.pumpAndSettle();

    // Step 1: Index & quick jump.
    expect(find.text('الفهرس والانتقال السريع'), findsOneWidget);
    expect(find.text('١ / ٥'), findsOneWidget);

    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();

    // Step 2: Menu & tools.
    expect(find.text('القائمة والأدوات'), findsOneWidget);
    expect(find.text('٢ / ٥'), findsOneWidget);

    // Previous goes back to step 1.
    await tester.tap(find.text('السابق'));
    await tester.pumpAndSettle();
    expect(find.text('الفهرس والانتقال السريع'), findsOneWidget);

    // Advance through all steps to finish.
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.text('العلامات المرجعية والصفحة'), findsOneWidget);

    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.text('التفاعل مع الآية'), findsOneWidget);

    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.text('تسجيل موضع إحكام'), findsOneWidget);
    expect(find.text('تم'), findsOneWidget);

    await tester.tap(find.text('تم'));
    await tester.pumpAndSettle();
    expect(find.text('تسجيل موضع إحكام'), findsNothing);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(MushafProductTour.tourCompletedKey), isTrue);
  });

  test(
    'MushafObservationController suppresses empty loadPage notifications and caches filtered lists',
    () async {
      SharedPreferences.setMockInitialValues({});
      final controller = MushafObservationController();
      var globalNotifications = 0;
      var page10Notifications = 0;
      var page11Notifications = 0;
      controller.addListener(() => globalNotifications++);
      controller.pageListenable(10).addListener(() => page10Notifications++);
      controller.pageListenable(11).addListener(() => page11Notifications++);

      // Loading an empty page should not emit redundant rebuild notifications.
      await controller.loadPage(10);
      expect(globalNotifications, 0);
      expect(page10Notifications, 0);
      expect(identical(controller.observationsForPage(10), controller.observationsForPage(10)), isTrue);

      // Creating an observation on page 10 notifies only page 10 (not page 11).
      await controller.createObservation(
        10,
        const WordPosition(surah: 2, verse: 62, wordIndex: 0),
        const WordPosition(surah: 2, verse: 62, wordIndex: 1),
        ObservationType.mistake,
        null,
      );
      expect(page10Notifications, 1);
      expect(page11Notifications, 0);

      final cachedA = controller.observationsForPage(10);
      final cachedB = controller.observationsForPage(10);
      expect(identical(cachedA, cachedB), isTrue);
      expect(cachedA, hasLength(1));

      // Reloading unchanged page 10 from DB should not emit extra notifications.
      final prevPage10 = page10Notifications;
      await controller.loadPage(10);
      expect(page10Notifications, prevPage10);

      controller.dispose();
    },
  );
}
