import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ihkam_mobile/main.dart';
import 'package:ihkam_mobile/quran_page.dart';
import 'package:qcf_quran/qcf_quran.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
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

      await tester.pumpWidget(const MyApp());
      await tester.pump();

      final qcfPageFinder = find.byType(QcfPage);
      expect(qcfPageFinder, findsOneWidget);

      final rect = tester.getRect(qcfPageFinder);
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

    await tester.pumpWidget(const MyApp(initialPageNumber: 42));
    await tester.pump();

    final page = tester.widget<QcfPage>(find.byType(QcfPage));
    expect(page.pageNumber, 42);

    // PageviewQuran uses RTL horizontal paging: dragging right advances page.
    await tester.drag(find.byType(PageView), const Offset(500, 0));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(QuranPage.lastPageKey), 43);
  });
}
