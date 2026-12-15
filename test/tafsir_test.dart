import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ihkam/core/theme/app_theme.dart';
import 'package:ihkam/features/mushaf/data/tafsir_repository.dart';
import 'package:ihkam/features/mushaf/widgets/ayah_tafsir_tab.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('cleanTafsirHtml strips tags, preserves paragraphs, and decodes entities', () {
    const raw =
        '<p>القول في تأويل &quot;الله&quot;<br/>أي: المعبود بحق.</p>'
        '<p lang="ar">وهذا <span class="red">بيان</span> &amp; توضيح&#39;.</p>';

    final cleaned = cleanTafsirHtml(raw);
    expect(
      cleaned,
      'القول في تأويل "الله"\nأي: المعبود بحق.\n\nوهذا بيان & توضيح\'.',
    );
  });

  test('TafsirRepository fetches Al Quran Cloud response on demand', () async {
    SharedPreferences.setMockInitialValues({});

    int fetchCount = 0;
    final repo = TafsirRepository.withHttpGet((uri) async {
      fetchCount++;
      expect(uri.toString(), 'https://api.alquran.cloud/v1/ayah/1:1/ar.muyassar');
      return jsonEncode({
        'code': 200,
        'status': 'OK',
        'data': {'text': 'تفسير البسملة الميسر'},
      });
    });

    final muyassar = tafsirSourceById('muyassar');
    final first = await repo.getTafsir(source: muyassar, surah: 1, verse: 1);
    expect(first.text, 'تفسير البسملة الميسر');
    expect(fetchCount, 1);
  });

  test('TafsirRepository parses and cleans Quran.com HTML response', () async {
    SharedPreferences.setMockInitialValues({});

    final repo = TafsirRepository.withHttpGet((uri) async {
      expect(
        uri.toString(),
        'https://api.quran.com/api/v4/tafsirs/15/by_ayah/2:255',
      );
      return jsonEncode({
        'tafsir': {
          'text': '<p>تفسير <span class="blue">الطبري</span> لآية الكرسي.</p>',
        },
      });
    });

    final tabari = tafsirSourceById('tabari');
    final entry = await repo.getTafsir(source: tabari, surah: 2, verse: 255);
    expect(entry.text, 'تفسير الطبري لآية الكرسي.');
  });

  test('TafsirRepository throws TafsirFetchException on non-JSON response', () async {
    final repo = TafsirRepository.withHttpGet((_) async => '<html>Captive Portal</html>');
    await expectLater(
      repo.getTafsir(source: tafsirSourceById('muyassar'), surah: 1, verse: 1),
      throwsA(isA<TafsirFetchException>()),
    );
  });

  testWidgets('AyahTafsirTab shows offline retry and loads on retry + edition switch',
      (tester) async {
    SharedPreferences.setMockInitialValues({});

    bool failNext = true;
    final repo = TafsirRepository.withHttpGet((uri) async {
      if (failNext) {
        throw const TafsirFetchException(
          'تعذر الاتصال بالإنترنت. يرجى التحقق من الاتصال والمحاولة مرة أخرى.',
          isNetworkError: true,
        );
      }
      if (uri.path.contains('ar.muyassar')) {
        return jsonEncode({
          'code': 200,
          'data': {'text': 'نص التفسير الميسر'},
        });
      }
      return jsonEncode({
        'tafsir': {'text': '<p>نص تفسير السعدي</p>'},
      });
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: AyahTafsirTab(
            surah: 1,
            verse: 1,
            repository: repo,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('تعذر الاتصال بالإنترنت. يرجى التحقق من الاتصال والمحاولة مرة أخرى.'),
      findsOneWidget,
    );
    expect(find.text('إعادة المحاولة'), findsOneWidget);

    failNext = false;
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pumpAndSettle();

    expect(find.text('نص التفسير الميسر'), findsOneWidget);

    // Switch edition to السعدي.
    await tester.tap(find.text('التفسير الميسر'));
    await tester.pumpAndSettle();

    expect(find.text('اختر كتاب التفسير'), findsOneWidget);
    await tester.tap(find.text('تفسير السعدي'));
    await tester.pumpAndSettle();

    expect(find.text('نص تفسير السعدي'), findsOneWidget);
  });
}
