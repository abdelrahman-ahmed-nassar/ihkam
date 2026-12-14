import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ihkam/core/database/app_database.dart';
import 'package:ihkam/core/quran/quran_metadata.dart';
import 'package:ihkam/features/memorization/data/analytics_repository.dart';
import 'package:ihkam/features/memorization/data/observation_repository.dart';
import 'package:ihkam/features/memorization/models/memorization_observation.dart';
import 'package:ihkam/features/memorization/utils/flashcard_text_helper.dart';
import 'package:ihkam/features/memorization/utils/observation_text_helper.dart';
import 'package:ihkam/features/mushaf/data/tadabbur_repository.dart';
import 'package:ihkam/features/mushaf/pages/quran_page.dart';
import 'package:ihkam/features/mushaf/widgets/mushaf_page.dart';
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

    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();

    expect(find.text('الإعدادات'), findsOneWidget);
    await tester.tap(find.text('إظهار علامات الإحكام'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<MushafPage>(find.byType(MushafPage)).observations,
      isEmpty,
    );

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(QuranPage.showMarkersKey), isFalse);

    await tester.tap(find.text('إظهار علامات الإحكام'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<MushafPage>(find.byType(MushafPage)).observations,
      hasLength(1),
    );
    expect(prefs.getBool(QuranPage.showMarkersKey), isTrue);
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
    expect(find.text('قريباً'), findsOneWidget);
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
    await tester.tap(find.byIcon(Icons.delete_outline));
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
    await tester.tap(find.byIcon(Icons.delete_outline));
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
}
