import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ihkam/core/theme/app_theme_controller.dart';
import 'package:ihkam/core/utils/reading_wakelock.dart';
import 'package:ihkam/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  tearDown(() {
    ReadingWakelock.resetForTest();
  });

  test('AppThemeController defaults keepScreenOn to true and persists changes',
      () async {
    SharedPreferences.setMockInitialValues({});
    final controller = await AppThemeController.load();
    expect(controller.keepScreenOn, isTrue);

    await controller.setKeepScreenOn(false);
    expect(controller.keepScreenOn, isFalse);

    final reloaded = await AppThemeController.load();
    expect(reloaded.keepScreenOn, isFalse);
  });

  testWidgets(
      'QuranPage keeps screen awake only while active, resumed, and enabled',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final controller = await AppThemeController.load();
    final calls = <bool>[];
    ReadingWakelock.debugToggleOverride = (enable) async {
      calls.add(enable);
    };

    await tester.pumpWidget(
      IhkamApp(initialPageNumber: 1, themeController: controller),
    );
    await tester.pumpAndSettle();

    expect(calls, [true]);

    // Backgrounding the app releases the wakelock; resuming re-enables it.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(calls.last, isFalse);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(calls.last, isTrue);

    // Navigating to SettingsPage releases the wakelock while off the Mushaf.
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إعدادات التطبيق'));
    await tester.pumpAndSettle();
    expect(calls.last, isFalse);

    // Returning to QuranPage re-enables it while the setting is ON.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(calls.last, isTrue);

    // Disabling the setting keeps it off even after returning to QuranPage.
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إعدادات التطبيق'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('إبقاء الشاشة مضاءة'),
      200,
    );
    await tester.tap(find.text('إبقاء الشاشة مضاءة'));
    await tester.pumpAndSettle();
    expect(controller.keepScreenOn, isFalse);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(calls.last, isFalse);
  });
}
