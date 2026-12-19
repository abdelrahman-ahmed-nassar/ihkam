import 'package:flutter/material.dart';

import '../../../core/accounts/account_controller.dart';
import '../../../core/accounts/user_account.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import 'account_avatar.dart';
import 'account_form_sheet.dart';

/// Opens the Chrome-style profile switcher & management bottom sheet.
Future<void> showAccountsSheet({
  required BuildContext context,
  required AccountController controller,
}) {
  return showAppBottomSheet<void>(
    context: context,
    builder: (_) => _AccountsSheet(controller: controller),
  );
}

class _AccountsSheet extends StatefulWidget {
  final AccountController controller;

  const _AccountsSheet({required this.controller});

  @override
  State<_AccountsSheet> createState() => _AccountsSheetState();
}

class _AccountsSheetState extends State<_AccountsSheet> {
  bool _isSwitching = false;
  String? _errorMessage;

  Future<void> _switchTo(UserAccount account) async {
    if (_isSwitching) return;
    if (account.id == widget.controller.activeAccountId) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _isSwitching = true;
      _errorMessage = null;
    });
    try {
      await widget.controller.switchAccount(account.id);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'تعذر التبديل إلى هذا الحساب. حاول مرة أخرى.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSwitching = false);
      }
    }
  }

  Future<void> _createNew() async {
    final previousActiveId = widget.controller.activeAccountId;
    final changed = await showAccountFormSheet(
      context: context,
      controller: widget.controller,
    );
    if (!mounted) return;
    if (changed == true &&
        widget.controller.activeAccountId != previousActiveId) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _editAccount(UserAccount account) async {
    final previousActiveId = widget.controller.activeAccountId;
    final changed = await showAccountFormSheet(
      context: context,
      controller: widget.controller,
      existingAccount: account,
    );
    if (!mounted) return;
    if (changed == true &&
        widget.controller.activeAccountId != previousActiveId) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);

    return PopScope(
      canPop: !_isSwitching,
      child: AppSheetShell(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final accounts = widget.controller.accounts;
            final activeId = widget.controller.activeAccountId;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.people_outline_rounded,
                      color: palette.ink,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'الحسابات',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: palette.ink,
                        ),
                      ),
                    ),
                    if (_isSwitching)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: palette.accentGreen,
                          ),
                        ),
                      )
                    else
                      TextButton.icon(
                        onPressed: _createNew,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('حساب جديد'),
                        style: TextButton.styleFrom(
                          foregroundColor: palette.accentGreen,
                          textStyle: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'كل حساب له نسخة مستقلة من المصحف في المواضع والعلامات والتدبر والمظهر.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: palette.mutedInk,
                    height: 1.4,
                  ),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: palette.danger.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: palette.danger.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: palette.danger,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * 0.45,
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: accounts.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final account = accounts[index];
                      final isActive = account.id == activeId;

                      return Material(
                        color: isActive
                            ? palette.accentGreen.withValues(alpha: 0.1)
                            : palette.cardBg,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: isActive
                                ? palette.accentGreen
                                : palette.borderSubtle,
                            width: isActive ? 1.5 : 1,
                          ),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: _isSwitching ? null : () => _switchTo(account),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                AccountAvatar(account: account, size: 40),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          account.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: palette.ink,
                                          ),
                                        ),
                                      ),
                                      if (isActive) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: palette.accentGreen,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: const Text(
                                            'الحالي',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'تعديل الحساب',
                                  onPressed: _isSwitching
                                      ? null
                                      : () => _editAccount(account),
                                  icon: Icon(
                                    Icons.edit_outlined,
                                    size: 19,
                                    color: palette.mutedInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
