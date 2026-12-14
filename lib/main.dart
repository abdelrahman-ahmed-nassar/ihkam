import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme/app_theme.dart';
import 'features/mushaf/pages/quran_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final initialPage = QuranPage.clampPage(prefs.getInt(QuranPage.lastPageKey));
  runApp(IhkamApp(initialPageNumber: initialPage));
}

class IhkamApp extends StatelessWidget {
  final int initialPageNumber;

  const IhkamApp({super.key, this.initialPageNumber = 1});

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(392.72727272727275, 800.7272727272727),
      minTextAdapt: true,
      enableScaleText: () => false,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1)),
          child: MaterialApp(
            title: 'إحكام',
            locale: const Locale('ar'),
            theme: AppTheme.light,
            debugShowCheckedModeBanner: false,
            builder: (context, child) {
              return Directionality(
                textDirection: TextDirection.rtl,
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: QuranPage(initialPageNumber: initialPageNumber),
          ),
        );
      },
    );
  }
}
