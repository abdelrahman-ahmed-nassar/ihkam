import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ihkam_mobile/main.dart';
import 'package:qcf_quran/qcf_quran.dart';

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
}
