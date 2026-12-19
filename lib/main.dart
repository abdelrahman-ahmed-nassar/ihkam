import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/accounts/account_controller.dart';
import 'core/accounts/account_preferences.dart';
import 'core/accounts/user_account.dart';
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

  @override
  void initState() {
    super.initState();
    _ownsController = widget.themeController == null;
    _themeController = widget.themeController ?? AppThemeController();
    _ownsAccountController = widget.accountController == null;
    _accountController = widget.accountController ?? AccountController();
    _lastSwitchVersion = _accountController.switchVersion;
    _accountController.addListener(_onAccountChanged);
    if (_ownsAccountController) {
      _accountController.syncFromPrefs();
    }
  }

  void _onAccountChanged() {
    if (_accountController.switchVersion != _lastSwitchVersion) {
      _lastSwitchVersion = _accountController.switchVersion;
      _themeController.reload();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _navigatorKey.currentState?.popUntil((route) => route.isFirst);
      });
    }
  }

  @override
  void dispose() {
    _accountController.removeListener(_onAccountChanged);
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
                    home: _AccountMushafRoot(
                      initialPageNumber: widget.initialPageNumber,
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
  final int initialPageNumber;

  const _AccountMushafRoot({required this.initialPageNumber});

  @override
  Widget build(BuildContext context) {
    final accountController = AccountController.maybeOf(context);
    final switchVersion = accountController?.switchVersion ?? 0;
    final activeId =
        accountController?.activeAccountId ?? UserAccount.defaultId;
    final targetPage = switchVersion == 0
        ? initialPageNumber
        : QuranPage.clampPage(accountController?.pendingInitialPage);
    return QuranPage(
      key: ValueKey('quran_${activeId}_$switchVersion'),
      initialPageNumber: targetPage,
    );
  }
}
