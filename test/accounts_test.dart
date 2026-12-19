import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ihkam/core/accounts/account_controller.dart';
import 'package:ihkam/core/accounts/account_preferences.dart';
import 'package:ihkam/core/accounts/user_account.dart';
import 'package:ihkam/core/database/app_database.dart';
import 'package:ihkam/core/quran/word_position.dart';
import 'package:ihkam/core/theme/app_colors.dart';
import 'package:ihkam/core/theme/app_theme_controller.dart';
import 'package:ihkam/features/memorization/data/observation_repository.dart';
import 'package:ihkam/features/memorization/data/session_repository.dart';
import 'package:ihkam/features/memorization/models/memorization_observation.dart';
import 'package:ihkam/features/memorization/models/observation_display_mode.dart';
import 'package:ihkam/features/memorization/models/observation_type.dart';
import 'package:ihkam/features/mushaf/controllers/mushaf_preferences_store.dart';
import 'package:ihkam/features/mushaf/data/bookmark_repository.dart';
import 'package:ihkam/features/mushaf/data/tadabbur_repository.dart';
import 'package:ihkam/features/mushaf/widgets/mushaf_page.dart';
import 'package:ihkam/features/mushaf/widgets/mushaf_product_tour.dart';
import 'package:ihkam/main.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;

  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('ihkam_accounts_test_');
    AccountPreferences.activeAccountId = UserAccount.defaultId;
    AppDatabase.instance = AppDatabase.withPath(
      p.join(tempDir.path, AppDatabase.dbName),
    );
  });

  tearDown(() async {
    await AppDatabase.instance.close();
    AccountPreferences.activeAccountId = UserAccount.defaultId;
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  AppDatabase buildTestDb(UserAccount account) =>
      AppDatabase.withPath(p.join(tempDir.path, account.dbFileName));

  Future<void> deleteTestDb(UserAccount account) async {
    final file = File(p.join(tempDir.path, account.dbFileName));
    if (file.existsSync()) {
      file.deleteSync();
    }
  }

  test(
    'isolates observations, bookmarks, tadabbur, sessions, and prefs per account',
    () async {
      SharedPreferences.setMockInitialValues({
        MushafPreferencesStore.lastPageKey: 42,
        AppThemeController.themeStyleKey: AppThemeStyle.green.key,
      });
      final prefs = await SharedPreferences.getInstance();
      final controller = await AccountController.load(
        prefs,
        buildTestDb,
        deleteTestDb,
      );

      expect(controller.accounts, hasLength(1));
      expect(controller.activeAccount.id, UserAccount.defaultId);
      expect(await controller.getLastReadPage(UserAccount.defaultId), 42);

      // Seed data in the default account.
      await ObservationRepository.instance.insertObservation(
        MemorizationObservation.normalized(
          pageNumber: 42,
          a: const WordPosition(surah: 2, verse: 255, wordIndex: 1),
          b: const WordPosition(surah: 2, verse: 255, wordIndex: 3),
          type: ObservationType.hesitation,
          note: 'ملاحظة الحساب الرئيسي',
        ),
      );
      await BookmarkRepository.instance.save(pageNumber: 42, label: 'الرئيسي');
      await TadabburRepository.instance.saveForAyah(
        surah: 2,
        verse: 255,
        note: 'تدبر الحساب الرئيسي',
      );
      await SessionRepository.instance.startSession(name: 'جلسة الرئيسي');

      // Create a second account (automatically switches to it).
      final brother = await controller.createAccount(
        name: 'مصحف أخي',
        colorValue: AccountAvatarColors.values[1],
        iconKey: AccountAvatarIcon.person.key,
      );

      expect(controller.accounts, hasLength(2));
      expect(controller.activeAccountId, brother.id);
      expect(await controller.getLastReadPage(brother.id), 1);

      // Second account starts completely clean.
      expect(
        await ObservationRepository.instance.getAllObservations(),
        isEmpty,
      );
      expect(await BookmarkRepository.instance.getAll(), isEmpty);
      expect(await TadabburRepository.instance.getAll(), isEmpty);
      expect(await SessionRepository.instance.getActiveSession(), isNull);

      // Seed distinct data in the second account.
      final brotherPrefs = MushafPreferencesStore();
      await brotherPrefs.saveLastPage(128);
      await brotherPrefs.saveDisplayMode(ObservationDisplayMode.underline);
      final brotherTheme = await AppThemeController.load(prefs);
      await brotherTheme.setStyle(AppThemeStyle.blue);

      await ObservationRepository.instance.insertObservation(
        MemorizationObservation.normalized(
          pageNumber: 128,
          a: const WordPosition(surah: 6, verse: 1, wordIndex: 1),
          b: const WordPosition(surah: 6, verse: 1, wordIndex: 2),
          type: ObservationType.mistake,
          note: 'ملاحظة أخي',
        ),
      );
      await BookmarkRepository.instance.save(pageNumber: 128, label: 'أخي');

      // Switch back to default account and confirm original data & prefs.
      final returnedPage = await controller.switchAccount(UserAccount.defaultId);
      expect(returnedPage, 42);

      final defaultObs =
          await ObservationRepository.instance.getAllObservations();
      expect(defaultObs, hasLength(1));
      expect(defaultObs.first.note, 'ملاحظة الحساب الرئيسي');

      final defaultBookmarks = await BookmarkRepository.instance.getAll();
      expect(defaultBookmarks.map((b) => b.pageNumber), [42]);

      final defaultTadabbur = await TadabburRepository.instance.getAll();
      expect(defaultTadabbur.map((t) => t.note), ['تدبر الحساب الرئيسي']);

      final defaultSession =
          await SessionRepository.instance.getActiveSession();
      expect(defaultSession?.name, 'جلسة الرئيسي');

      await brotherTheme.reload(prefs);
      expect(brotherTheme.style, AppThemeStyle.green);

      // Delete brother's account and confirm DB file & scoped prefs are removed.
      await controller.deleteAccount(brother.id);
      expect(controller.accounts, hasLength(1));
      expect(
        File(p.join(tempDir.path, brother.dbFileName)).existsSync(),
        isFalse,
      );
      expect(
        prefs.getKeys().where((k) => k.startsWith('profile_${brother.id}_')),
        isEmpty,
      );
      expect(
        () => controller.deleteAccount(UserAccount.defaultId),
        throwsStateError,
      );
    },
  );

  testWidgets(
    'creates and switches accounts via UI, isolating Mushaf page, theme, and observations',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        MushafProductTour.tourCompletedKey: true,
      });
      final prefs = await SharedPreferences.getInstance();
      final accountController = await AccountController.load(
        prefs,
        buildTestDb,
        deleteTestDb,
      );
      final themeController = await AppThemeController.load(prefs);

      // Put an observation on page 1 in the default account.
      await ObservationRepository.instance.insertObservation(
        MemorizationObservation.normalized(
          pageNumber: 1,
          a: const WordPosition(surah: 1, verse: 1, wordIndex: 1),
          b: const WordPosition(surah: 1, verse: 1, wordIndex: 2),
          type: ObservationType.hesitation,
          note: 'موضع افتراضي',
        ),
      );

      await tester.pumpWidget(
        IhkamApp(
          initialPageNumber: 1,
          themeController: themeController,
          accountController: accountController,
        ),
      );
      await tester.pumpAndSettle();

      // Default account has 1 observation on page 1.
      var mushafPage = tester.widget<MushafPage>(find.byType(MushafPage).first);
      expect(mushafPage.observations, hasLength(1));
      expect(mushafPage.pageNumber, 1);

      // Swipe to page 2 in default account so it saves last page = 2.
      await tester.drag(find.byType(PageView), const Offset(500, 0));
      await tester.pumpAndSettle();
      expect(tester.widget<MushafPage>(find.byType(MushafPage).first).pageNumber, 2);

      // Open drawer and open Accounts sheet to create a new account.
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      expect(find.text(UserAccount.defaultName), findsOneWidget);

      await tester.tap(find.text(UserAccount.defaultName));
      await tester.pumpAndSettle();
      expect(find.text('الحسابات'), findsOneWidget);

      await tester.tap(find.text('حساب جديد'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'مصحف المراجعة');
      await tester.pump();
      await tester.tap(find.text('إنشاء الحساب'));
      await tester.pumpAndSettle();

      // Now on the new account at page 1 with 0 observations.
      expect(accountController.activeAccount.name, 'مصحف المراجعة');
      mushafPage = tester.widget<MushafPage>(find.byType(MushafPage).first);
      expect(mushafPage.pageNumber, 1);
      expect(mushafPage.observations, isEmpty);

      // Open drawer, open Accounts sheet, and switch back to default account.
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      await tester.tap(find.text('مصحف المراجعة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(UserAccount.defaultName));
      await tester.pumpAndSettle();

      // Back on default account at page 2!
      expect(accountController.activeAccountId, UserAccount.defaultId);
      mushafPage = tester.widget<MushafPage>(find.byType(MushafPage).first);
      expect(mushafPage.pageNumber, 2);
    },
  );
}
