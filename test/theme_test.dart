import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ihkam/core/theme/app_colors.dart';
import 'package:ihkam/core/theme/app_theme_controller.dart';
import 'package:ihkam/features/mushaf/widgets/mushaf_page.dart';
import 'package:ihkam/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  test('AppThemeController persists and restores style and night mode', () async {
    SharedPreferences.setMockInitialValues({});
    final controller = await AppThemeController.load();
    expect(controller.style, AppThemeStyle.parchment);
    expect(controller.isNightMode, isFalse);
    expect(controller.palette.paperBg, AppPalette.parchment.paperBg);

    await controller.setStyle(AppThemeStyle.green);
    expect(controller.style, AppThemeStyle.green);
    expect(controller.isNightMode, isFalse);
    expect(controller.palette.paperBg, AppPalette.green.paperBg);

    await controller.setNightMode(true);
    expect(controller.isNightMode, isTrue);
    expect(controller.style, AppThemeStyle.green);
    expect(controller.palette.paperBg, AppPalette.night.paperBg);

    // Reloading from SharedPreferences restores both values.
    final reloaded = await AppThemeController.load();
    expect(reloaded.isNightMode, isTrue);
    expect(reloaded.style, AppThemeStyle.green);
    expect(reloaded.palette.paperBg, AppPalette.night.paperBg);

    // Picking a light swatch exits Night Mode.
    await reloaded.setStyle(AppThemeStyle.blue);
    expect(reloaded.isNightMode, isFalse);
    expect(reloaded.style, AppThemeStyle.blue);
    expect(reloaded.palette.paperBg, AppPalette.blue.paperBg);
  });

  testWidgets('switches app-wide theme and night mode from settings drawer', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final controller = await AppThemeController.load();

    await tester.pumpWidget(
      IhkamApp(initialPageNumber: 1, themeController: controller),
    );
    await tester.pumpAndSettle();

    // Default parchment theme.
    var materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.theme?.scaffoldBackgroundColor, AppPalette.parchment.paperBg);

    // Open settings drawer and navigate to SettingsPage.
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إعدادات التطبيق'));
    await tester.pumpAndSettle();

    expect(find.text('المظهر'), findsOneWidget);

    // Enable Night Mode in the Appearance section.
    await tester.tap(find.text('الوضع الليلي'));
    await tester.pumpAndSettle();

    materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.theme?.scaffoldBackgroundColor, AppPalette.night.paperBg);
    expect(materialApp.theme?.brightness, Brightness.dark);

    // Select Blue swatch on ThemeSettingsPage; exits Night Mode and updates app-wide.
    await tester.tap(find.text(AppThemeStyle.blue.labelAr));
    await tester.pumpAndSettle();

    materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.theme?.scaffoldBackgroundColor, AppPalette.blue.paperBg);
    expect(materialApp.theme?.brightness, Brightness.light);

    // Return to Mushaf and verify MushafPage received the Blue theme.
    await tester.pageBack();
    await tester.pumpAndSettle();

    final mushafPage = tester.widget<MushafPage>(find.byType(MushafPage).first);
    expect(mushafPage.theme.verseTextColor, AppPalette.blue.verseTextColor);
    expect(mushafPage.theme.pageBackgroundColor, AppPalette.blue.paperBg);

    // Open drawer and navigate to AboutPage to confirm it inherits Blue palette.
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('عن التطبيق'));
    await tester.pumpAndSettle();
    final aboutScaffold = tester.widget<Scaffold>(find.byType(Scaffold).last);
    expect(aboutScaffold.backgroundColor, AppPalette.blue.paperBg);
  });
}
