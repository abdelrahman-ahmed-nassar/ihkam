import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme/app_theme.dart';
import 'core/theme/app_theme_controller.dart';
import 'features/mushaf/pages/quran_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final initialPage = QuranPage.clampPage(prefs.getInt(QuranPage.lastPageKey));
  final themeController = await AppThemeController.load(prefs);
  runApp(
    IhkamApp(
      initialPageNumber: initialPage,
      themeController: themeController,
    ),
  );
}

class IhkamApp extends StatefulWidget {
  final int initialPageNumber;
  final AppThemeController? themeController;

  const IhkamApp({
    super.key,
    this.initialPageNumber = 1,
    this.themeController,
  });

  @override
  State<IhkamApp> createState() => _IhkamAppState();
}

class _IhkamAppState extends State<IhkamApp> {
  late final AppThemeController _themeController;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.themeController == null;
    _themeController = widget.themeController ?? AppThemeController();
  }

  @override
  void dispose() {
    if (_ownsController) {
      _themeController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppThemeScope(
      controller: _themeController,
      child: ListenableBuilder(
        listenable: _themeController,
        builder: (context, _) {
          final theme = AppTheme.fromPalette(_themeController.palette);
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
                  theme: theme,
                  debugShowCheckedModeBanner: false,
                  builder: (context, child) {
                    return Directionality(
                      textDirection: TextDirection.rtl,
                      child: child ?? const SizedBox.shrink(),
                    );
                  },
                  home: QuranPage(initialPageNumber: widget.initialPageNumber),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
