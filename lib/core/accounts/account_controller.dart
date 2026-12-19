import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../database/app_database.dart';
import 'account_preferences.dart';
import 'user_account.dart';

typedef AccountDatabaseBuilder = AppDatabase Function(UserAccount account);
typedef AccountDatabaseDeleter = Future<void> Function(UserAccount account);
typedef AccountBeforeSwitchNotify = Future<void> Function();

/// Manages local passwordless accounts (Chrome-style profiles), persisting
/// the profile list and active profile ID in [SharedPreferences] and switching
/// [AppDatabase.instance] + [AccountPreferences.activeAccountId] when active
/// profile changes.
class AccountController extends ChangeNotifier {
  static const accountsListKey = 'accounts_list_v1';
  static const activeAccountIdKey = 'active_account_id_v1';

  final List<UserAccount> _accounts;
  final SharedPreferences? _injectedPrefs;
  final AccountDatabaseBuilder? _dbBuilder;
  final AccountDatabaseDeleter? _dbDeleter;

  AccountBeforeSwitchNotify? onBeforeSwitchNotify;
  Future<void> _pendingOp = Future<void>.value();

  String _activeAccountId;
  int _switchVersion = 0;
  int _pendingInitialPage = 1;
  bool _disposed = false;

  AccountController({
    List<UserAccount>? initialAccounts,
    String? initialActiveAccountId,
    SharedPreferences? prefs,
    this._dbBuilder,
    this._dbDeleter,
    this.onBeforeSwitchNotify,
  })  : _accounts = initialAccounts != null && initialAccounts.isNotEmpty
            ? List<UserAccount>.from(initialAccounts)
            : [UserAccount.defaultAccount()],
        _injectedPrefs = prefs,
        _activeAccountId = UserAccount.defaultId {
    final candidateId = initialActiveAccountId ?? _accounts.first.id;
    final matched = _accounts.any((a) => a.id == candidateId);
    _activeAccountId = matched ? candidateId : _accounts.first.id;
    AccountPreferences.activeAccountId = _activeAccountId;
  }

  List<UserAccount> get accounts => List.unmodifiable(_accounts);

  String get activeAccountId => _activeAccountId;

  UserAccount get activeAccount => _accounts.firstWhere(
        (a) => a.id == _activeAccountId,
        orElse: () => _accounts.first,
      );

  bool get hasMultipleAccounts => _accounts.length > 1;

  int get switchVersion => _switchVersion;

  int get pendingInitialPage => _pendingInitialPage;

  Future<SharedPreferences> _getPrefs() async =>
      _injectedPrefs ?? await SharedPreferences.getInstance();

  Future<T> _synchronized<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _pendingOp = _pendingOp.catchError((_) {}).then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  /// Loads persisted accounts from [prefs] (or [SharedPreferences.getInstance]),
  /// migrating any pre-accounts installation seamlessly to `'default'`, and
  /// activates the active account's database.
  static Future<AccountController> load([
    SharedPreferences? prefs,
    AccountDatabaseBuilder? dbBuilder,
    AccountDatabaseDeleter? dbDeleter,
  ]) async {
    final p = prefs ?? await SharedPreferences.getInstance();
    final loaded = _readAccountsFromPrefs(p);
    final controller = AccountController(
      initialAccounts: loaded.accounts,
      initialActiveAccountId: loaded.activeId,
      prefs: p,
      dbBuilder: dbBuilder,
      dbDeleter: dbDeleter,
    );
    if (!loaded.hadStoredList) {
      await controller._persist(p);
    }
    await controller._activateAccountDb(controller.activeAccount);
    return controller;
  }

  /// Syncs an un-loaded controller instance with persisted preferences.
  Future<void> syncFromPrefs() {
    return _synchronized(() async {
      final prefs = await _getPrefs();
      if (_disposed) return;
      final loaded = _readAccountsFromPrefs(prefs);
      if (!loaded.hadStoredList) return;
      final prevActiveId = _activeAccountId;
      _accounts
        ..clear()
        ..addAll(loaded.accounts);
      if (loaded.activeId != prevActiveId) {
        final target = _accounts.firstWhere(
          (a) => a.id == loaded.activeId,
          orElse: () => _accounts.first,
        );
        await _activateAccountState(prefs, target);
        await onBeforeSwitchNotify?.call();
      } else {
        _activeAccountId = loaded.activeId;
        AccountPreferences.activeAccountId = _activeAccountId;
      }
      if (!_disposed) {
        notifyListeners();
      }
    });
  }

  static ({
    List<UserAccount> accounts,
    String activeId,
    bool hadStoredList,
  }) _readAccountsFromPrefs(SharedPreferences prefs) {
    final rawJson = prefs.getString(accountsListKey);
    final parsed = <UserAccount>[];
    if (rawJson != null && rawJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawJson);
        if (decoded is List) {
          for (final item in decoded) {
            final acc = UserAccount.fromJson(item);
            if (acc != null && !parsed.any((e) => e.id == acc.id)) {
              parsed.add(acc);
            }
          }
        }
      } catch (_) {
        // Fallback to default account below if stored JSON is corrupted.
      }
    }
    final hadStoredList = parsed.isNotEmpty;
    if (parsed.isEmpty) {
      parsed.add(UserAccount.defaultAccount());
    }
    final storedActive = prefs.getString(activeAccountIdKey);
    final activeId = (storedActive != null &&
            parsed.any((a) => a.id == storedActive))
        ? storedActive
        : parsed.first.id;
    return (
      accounts: parsed,
      activeId: activeId,
      hadStoredList: hadStoredList,
    );
  }

  Future<void> _persist(SharedPreferences prefs) async {
    final encoded = jsonEncode(_accounts.map((a) => a.toJson()).toList());
    await Future.wait([
      prefs.setString(accountsListKey, encoded),
      prefs.setString(activeAccountIdKey, _activeAccountId),
    ]);
  }

  Future<void> _activateAccountDb(UserAccount target) async {
    if (_dbBuilder != null) {
      final nextDb = _dbBuilder(target);
      if (!identical(AppDatabase.instance, nextDb)) {
        await AppDatabase.instance.close();
        AppDatabase.instance = nextDb;
      }
      return;
    }
    if (!AppDatabase.instance.isCustomPath &&
        AppDatabase.instance.fileName != target.dbFileName) {
      await AppDatabase.instance.close();
      AppDatabase.instance = AppDatabase.forFileName(target.dbFileName);
    }
  }

  Future<void> _activateAccountState(
    SharedPreferences prefs,
    UserAccount target,
  ) async {
    await _activateAccountDb(target);
    _activeAccountId = target.id;
    AccountPreferences.activeAccountId = target.id;
    _pendingInitialPage = _readLastReadPage(prefs, target.id);
    _switchVersion++;
  }

  int _readLastReadPage(SharedPreferences prefs, String accountId) {
    final raw = prefs.getInt(
      AccountPreferences.scopedKey(AccountPreferences.lastPageKey, accountId),
    );
    if (raw == null || raw < 1) return 1;
    if (raw > totalPagesCount) return totalPagesCount;
    return raw;
  }

  /// Returns the saved last-read page for [accountId] (clamped `1..604`).
  Future<int> getLastReadPage(String accountId) async {
    final prefs = await _getPrefs();
    return _readLastReadPage(prefs, accountId);
  }

  /// Suggests the next unused color from [AccountAvatarColors.values].
  int nextSuggestedColorValue() {
    final used = _accounts.map((a) => a.colorValue).toSet();
    for (final c in AccountAvatarColors.values) {
      if (!used.contains(c)) return c;
    }
    return AccountAvatarColors
        .values[_accounts.length % AccountAvatarColors.values.length];
  }

  String _generateAccountId() {
    var candidate = 'p_${DateTime.now().microsecondsSinceEpoch}';
    var suffix = 1;
    while (_accounts.any((a) => a.id == candidate)) {
      candidate = 'p_${DateTime.now().microsecondsSinceEpoch}_$suffix';
      suffix++;
    }
    return candidate;
  }

  /// Creates a new independent account and optionally switches to it
  /// immediately (matching Chrome profile creation).
  Future<UserAccount> createAccount({
    required String name,
    required int colorValue,
    required String iconKey,
    bool switchToNew = true,
  }) {
    return _synchronized(() async {
      final trimmed = name.trim();
      final finalName =
          trimmed.isEmpty ? 'حساب ${_accounts.length + 1}' : trimmed;
      final account = UserAccount(
        id: _generateAccountId(),
        name: finalName,
        colorValue: colorValue,
        iconKey: iconKey,
        createdAt: DateTime.now().toUtc(),
      );
      final prefs = await _getPrefs();

      if (switchToNew) {
        await _activateAccountDb(account);
        _accounts.add(account);
        _activeAccountId = account.id;
        AccountPreferences.activeAccountId = account.id;
        _pendingInitialPage = _readLastReadPage(prefs, account.id);
        _switchVersion++;
        await _persist(prefs);
        await onBeforeSwitchNotify?.call();
      } else {
        _accounts.add(account);
        await _persist(prefs);
      }

      if (!_disposed) {
        notifyListeners();
      }
      return account;
    });
  }

  /// Updates an existing account's display name, color, or icon.
  Future<void> updateAccount(
    String accountId, {
    required String name,
    required int colorValue,
    required String iconKey,
  }) {
    return _synchronized(() async {
      final index = _accounts.indexWhere((a) => a.id == accountId);
      if (index == -1) return;
      final trimmed = name.trim();
      if (trimmed.isEmpty) return;

      _accounts[index] = _accounts[index].copyWith(
        name: trimmed,
        colorValue: colorValue,
        iconKey: iconKey,
      );
      final prefs = await _getPrefs();
      await _persist(prefs);
      if (!_disposed) {
        notifyListeners();
      }
    });
  }

  /// Switches the active profile to [accountId], closing the previous SQLite
  /// database and returning the target account's last-read page.
  Future<int> switchAccount(String accountId) {
    return _synchronized(() async {
      final target = _accounts.firstWhere(
        (a) => a.id == accountId,
        orElse: () => throw ArgumentError('Unknown account: $accountId'),
      );
      final prefs = await _getPrefs();
      if (target.id == _activeAccountId) {
        return _readLastReadPage(prefs, target.id);
      }
      await _activateAccountState(prefs, target);
      await prefs.setString(activeAccountIdKey, target.id);
      await onBeforeSwitchNotify?.call();
      if (!_disposed) {
        notifyListeners();
      }
      return _pendingInitialPage;
    });
  }

  /// Deletes [accountId] along with its SQLite database and scoped preferences.
  /// Throws [StateError] if attempting to delete the last remaining account.
  Future<void> deleteAccount(String accountId) {
    return _synchronized(() async {
      if (_accounts.length <= 1) {
        throw StateError('Cannot delete the only remaining account');
      }
      final index = _accounts.indexWhere((a) => a.id == accountId);
      if (index == -1) return;
      final target = _accounts[index];
      final wasActive = target.id == _activeAccountId;

      final remaining = _accounts.where((a) => a.id != accountId).toList();
      final prefs = await _getPrefs();
      if (wasActive) {
        await _activateAccountState(prefs, remaining.first);
      }

      _accounts.removeWhere((a) => a.id == accountId);
      await AccountPreferences.clearForAccount(prefs, accountId);
      await _persist(prefs);

      if (_dbDeleter != null) {
        await _dbDeleter(target);
      } else if (!AppDatabase.instance.isCustomPath) {
        await AppDatabase.deleteDatabaseFile(target.dbFileName);
      }

      if (wasActive) {
        await onBeforeSwitchNotify?.call();
      }
      if (!_disposed) {
        notifyListeners();
      }
    });
  }

  static AccountController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AccountScope>()
        ?.notifier;
  }

  static AccountController? read(BuildContext context) {
    return context
        .getInheritedWidgetOfExactType<AccountScope>()
        ?.notifier;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Inherited scope exposing [AccountController] to descendant widgets.
class AccountScope extends InheritedNotifier<AccountController> {
  const AccountScope({
    super.key,
    required AccountController controller,
    required super.child,
  }) : super(notifier: controller);
}
