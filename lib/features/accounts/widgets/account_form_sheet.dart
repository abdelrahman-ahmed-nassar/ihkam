import 'package:flutter/material.dart';

import '../../../core/accounts/account_controller.dart';
import '../../../core/accounts/user_account.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import 'account_avatar.dart';

/// Opens a bottom sheet to create a new account or edit an existing one.
/// Returns `true` if saved or deleted, `false`/`null` if cancelled.
Future<bool?> showAccountFormSheet({
  required BuildContext context,
  required AccountController controller,
  UserAccount? existingAccount,
}) {
  return showAppBottomSheet<bool>(
    context: context,
    builder: (_) => _AccountFormSheet(
      controller: controller,
      existingAccount: existingAccount,
    ),
  );
}

class _AccountFormSheet extends StatefulWidget {
  final AccountController controller;
  final UserAccount? existingAccount;

  const _AccountFormSheet({
    required this.controller,
    this.existingAccount,
  });

  @override
  State<_AccountFormSheet> createState() => _AccountFormSheetState();
}

class _AccountFormSheetState extends State<_AccountFormSheet> {
  static const int _maxNameLength = 40;

  late final TextEditingController _nameController;
  late int _selectedColorValue;
  late String _selectedIconKey;
  bool _isSaving = false;
  String? _errorMessage;

  bool get _isEditing => widget.existingAccount != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingAccount;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _selectedColorValue =
        existing?.colorValue ?? widget.controller.nextSuggestedColorValue();
    _selectedIconKey = existing?.iconKey ?? AccountAvatarIcon.book.key;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  UserAccount _previewAccountFor(String rawName) {
    final trimmed = rawName.trim();
    return UserAccount(
      id: widget.existingAccount?.id ?? 'preview',
      name: trimmed.isEmpty ? 'حساب جديد' : trimmed,
      colorValue: _selectedColorValue,
      iconKey: _selectedIconKey,
      createdAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    final trimmed = _nameController.text.trim();
    if (trimmed.isEmpty) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      if (_isEditing) {
        await widget.controller.updateAccount(
          widget.existingAccount!.id,
          name: trimmed,
          colorValue: _selectedColorValue,
          iconKey: _selectedIconKey,
        );
      } else {
        await widget.controller.createAccount(
          name: trimmed,
          colorValue: _selectedColorValue,
          iconKey: _selectedIconKey,
          switchToNew: true,
        );
      }
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'تعذر حفظ بيانات الحساب. حاول مرة أخرى.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _confirmAndDelete() async {
    final existing = widget.existingAccount;
    if (existing == null || !widget.controller.hasMultipleAccounts) return;
    final palette = AppColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: palette.paperBg,
          title: Text(
            'حذف الحساب؟',
            style: TextStyle(color: palette.ink, fontWeight: FontWeight.w700),
          ),
          content: Text(
            'سيتم حذف حساب «${existing.name}» مع جميع مواضع الإحكام والعلامات وملاحظات التدبر وجلسات المراجعة الخاصة به نهائياً.',
            style: TextStyle(color: palette.mutedInk, height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text('إلغاء', style: TextStyle(color: palette.mutedInk)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: palette.danger),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('حذف'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      await widget.controller.deleteAccount(existing.id);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'تعذر حذف الحساب. حاول مرة أخرى.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final canDelete = _isEditing && widget.controller.hasMultipleAccounts;

    return PopScope(
      canPop: !_isSaving,
      child: AppSheetShell(
        includeKeyboardInset: true,
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _nameController,
                    builder: (context, value, _) => AccountAvatar(
                      account: _previewAccountFor(value.text),
                      size: 42,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isEditing ? 'تعديل الحساب' : 'حساب جديد',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: palette.ink,
                          ),
                        ),
                        if (!_isEditing)
                          Text(
                            'مصحف مستقل بملاحظاته وعلاماته وموضع قراءته',
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.mutedInk,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (canDelete)
                    IconButton(
                      tooltip: 'حذف الحساب',
                      onPressed: _isSaving ? null : _confirmAndDelete,
                      icon: Icon(Icons.delete_outline, color: palette.danger),
                    ),
                ],
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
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
              const SizedBox(height: 16),
              TextField(
                controller: _nameController,
                autofocus: !_isEditing,
                maxLength: _maxNameLength,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) {
                  if (_nameController.text.trim().isNotEmpty && !_isSaving) {
                    _submit();
                  }
                },
                style: TextStyle(color: palette.ink, fontSize: 15),
                decoration: InputDecoration(
                  labelText: 'اسم الحساب',
                  hintText: 'مثال: حفظي، مصحف أخي، التدبر',
                  counterText: '',
                  filled: true,
                  fillColor: palette.cardBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: palette.borderSubtle),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: palette.borderSubtle),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: palette.accentGreen,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'اللون',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: palette.mutedInk,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final colorVal in AccountAvatarColors.values)
                    Semantics(
                      button: true,
                      selected: _selectedColorValue == colorVal,
                      label: AccountAvatarColors.labelFor(colorVal),
                      child: GestureDetector(
                        onTap: _isSaving
                            ? null
                            : () => setState(
                                  () => _selectedColorValue = colorVal,
                                ),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Color(colorVal),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _selectedColorValue == colorVal
                                  ? palette.ink
                                  : Colors.transparent,
                              width: 2.2,
                            ),
                          ),
                          child: _selectedColorValue == colorVal
                              ? const Icon(
                                  Icons.check_rounded,
                                  size: 18,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'الرمز',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: palette.mutedInk,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final iconOption in AccountAvatarIcon.values)
                    Tooltip(
                      message: iconOption.labelAr,
                      child: Semantics(
                        button: true,
                        selected: _selectedIconKey == iconOption.key,
                        label: iconOption.labelAr,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: _isSaving
                              ? null
                              : () => setState(
                                    () => _selectedIconKey = iconOption.key,
                                  ),
                          child: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: _selectedIconKey == iconOption.key
                                  ? Color(_selectedColorValue)
                                      .withValues(alpha: 0.16)
                                  : palette.cardBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _selectedIconKey == iconOption.key
                                    ? Color(_selectedColorValue)
                                    : palette.borderSubtle,
                                width: _selectedIconKey == iconOption.key
                                    ? 1.6
                                    : 1,
                              ),
                            ),
                            child: Icon(
                              iconOption.icon,
                              size: 20,
                              color: _selectedIconKey == iconOption.key
                                  ? Color(_selectedColorValue)
                                  : palette.mutedInk,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _nameController,
                builder: (context, value, _) {
                  final canSave = value.text.trim().isNotEmpty && !_isSaving;
                  return FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.accentGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: canSave ? _submit : null,
                    child: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            _isEditing ? 'حفظ التعديلات' : 'إنشاء الحساب',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
