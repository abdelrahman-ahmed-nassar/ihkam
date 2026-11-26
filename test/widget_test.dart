import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ihkam_mobile/main.dart';
import 'package:qcf_quran_plus/qcf_quran_plus.dart';

void main() {
  testWidgets('renders the sample pages and observes the RTL page boundaries', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(375, 667);

    await tester.runAsync(() async {
      await tester.pumpWidget(const MushafApp());
      final deadline = DateTime.now().add(const Duration(minutes: 2));
      while (find.byType(QuranPageView).evaluate().isEmpty) {
        if (DateTime.now().isAfter(deadline) ||
            find
                .text('Unable to prepare Mushaf fonts.')
                .evaluate()
                .isNotEmpty) {
          fail('The bundled Mushaf fonts failed to initialize.');
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    expect(find.text('Page 1 of 604'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.chevron_right),
          )
          .onPressed,
      isNull,
    );

    await tester.drag(find.byType(QuranPageView), const Offset(320, 0));
    await tester.pumpAndSettle();
    expect(find.text('Page 2 of 604'), findsOneWidget);

    for (final size in [const Size(375, 667), const Size(430, 932)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      for (final page in [1, 2, 3, 42, 604]) {
        await tester.tap(find.byTooltip('Go to page $page'));
        await tester.pumpAndSettle();
        expect(find.text('Page $page of 604'), findsOneWidget);
        expect(find.byKey(ValueKey('page_content_$page')), findsOneWidget);
        expect(QcfFontLoader.isFontLoaded(page), isTrue);
        expect(tester.takeException(), isNull);
      }
    }
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.chevron_left),
          )
          .onPressed,
      isNull,
    );
  }, timeout: const Timeout(Duration(minutes: 3)));
}
