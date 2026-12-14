import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

class IndexPillTile extends StatelessWidget {
  final String label;
  final String trailing;
  final bool isActive;
  final bool centerLabel;
  final VoidCallback onTap;

  const IndexPillTile({
    super.key,
    required this.label,
    required this.trailing,
    required this.isActive,
    this.centerLabel = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: isActive
            ? const BorderSide(color: AppColors.accentGreen, width: 1.4)
            : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  textAlign: centerLabel ? TextAlign.center : TextAlign.start,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    color: AppColors.ink,
                  ),
                ),
              ),
              Text(
                trailing,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.mutedInk,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
