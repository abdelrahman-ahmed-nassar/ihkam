import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/accounts/account_controller.dart';
import 'core/accounts/account_preferences.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_theme_controller.dart';
import 'features/mushaf/pages/quran_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final accountController = await AccountController.load(prefs);
  final initialPage = QuranPage.clampPage(
    prefs.getInt(AccountPreferences.scopedKey(QuranPage.lastPageKey)),
  );
  final themeController = await AppThemeController.load(prefs);
  runApp(
    IhkamApp(
      initialPageNumber: initialPage,
      themeController: themeController,
      accountController: accountController,
    ),
  );
}

class IhkamApp extends StatefulWidget {
  final int initialPageNumber;
  final AppThemeController? themeController;
  final AccountController? accountController;

  const IhkamApp({
    super.key,
    this.initialPageNumber = 1,
    this.themeController,
    this.accountController,
  });

  @override
  State<IhkamApp> createState() => _IhkamAppState();
}

class _IhkamAppState extends State<IhkamApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final AppThemeController _themeController;
  late final AccountController _accountController;
  late final bool _ownsController;
  late final bool _ownsAccountController;
  late int _lastSwitchVersion;
  late bool _initializing;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.themeController == null;
    _themeController = widget.themeController ?? AppThemeController();
    _ownsAccountController = widget.accountController == null;
    _accountController = widget.accountController ?? AccountController();
    _accountController.onBeforeSwitchNotify = _themeController.reload;
    _lastSwitchVersion = _accountController.switchVersion;
    _accountController.addListener(_onAccountChanged);
    _initializing = _ownsAccountController;
    if (_ownsAccountController) {
      _bootstrapOwnedControllers();
    }
  }

  Future<void> _bootstrapOwnedControllers() async {
    await _accountController.syncFromPrefs();
    if (_ownsController) {
      await _themeController.reload();
    }
    if (!mounted) return;
    setState(() {
      _lastSwitchVersion = _accountController.switchVersion;
      _initializing = false;
    });
  }

  void _onAccountChanged() {
    if (_initializing) return;
    if (_accountController.switchVersion != _lastSwitchVersion) {
      setState(() {
        _lastSwitchVersion = _accountController.switchVersion;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _navigatorKey.currentState?.popUntil((route) => route.isFirst);
      });
    }
  }

  @override
  void dispose() {
    _accountController.removeListener(_onAccountChanged);
    if (identical(
      _accountController.onBeforeSwitchNotify,
      _themeController.reload,
    )) {
      _accountController.onBeforeSwitchNotify = null;
    }
    if (_ownsController) {
      _themeController.dispose();
    }
    if (_ownsAccountController) {
      _accountController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AccountScope(
      controller: _accountController,
      child: AppThemeScope(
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
                    navigatorKey: _navigatorKey,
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
                    home: _initializing
                        ? ColoredBox(color: _themeController.palette.paperBg)
                        : _AccountMushafRoot(
                            activeAccountId: _accountController.activeAccountId,
                            switchVersion: _lastSwitchVersion,
                            initialPageNumber: _lastSwitchVersion == 0
                                ? widget.initialPageNumber
                                : QuranPage.clampPage(
                                    _accountController.pendingInitialPage,
                                  ),
                          ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _AccountMushafRoot extends StatelessWidget {
  final String activeAccountId;
  final int switchVersion;
  final int initialPageNumber;

  const _AccountMushafRoot({
    required this.activeAccountId,
    required this.switchVersion,
    required this.initialPageNumber,
  });

  @override
  Widget build(BuildContext context) {
    return QuranPage(
      key: ValueKey('quran_${activeAccountId}_$switchVersion'),
      initialPageNumber: initialPageNumber,
    );
  }
}
