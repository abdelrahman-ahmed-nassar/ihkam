import 'package:flutter/material.dart';

import '../../../core/accounts/user_account.dart';

/// Circular Chrome-profile-style avatar showing the account's color and icon.
class AccountAvatar extends StatelessWidget {
  final UserAccount account;
  final double size;
  final bool showBorder;
  final Color? borderColor;

  const AccountAvatar({
    super.key,
    required this.account,
    this.size = 36,
    this.showBorder = false,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final bg = account.color;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: showBorder
            ? Border.all(
                color: borderColor ?? Colors.white,
                width: 2,
              )
            : null,
      ),
      alignment: Alignment.center,
      child: Icon(
        account.avatarIcon.icon,
        size: size * 0.56,
        color: Colors.white,
      ),
    );
  }
}
