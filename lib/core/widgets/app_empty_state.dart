import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Centered empty-state placeholder with optional leading icon and action.
class AppEmptyState extends StatelessWidget {
  final String message;
  final IconData? icon;
  final double fontSize;
  final Widget? action;

  const AppEmptyState({
    super.key,
    required this.message,
    this.icon,
    this.fontSize = 15,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 36, color: palette.mutedInk),
              const SizedBox(height: 12),
            ],
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: palette.mutedInk,
                fontSize: fontSize,
                height: 1.6,
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: 12),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
