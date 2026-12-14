import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../models/observation_type.dart';

class ObservationTypeButton extends StatelessWidget {
  final ObservationType type;
  final bool selected;
  final VoidCallback onTap;

  const ObservationTypeButton({
    super.key,
    required this.type,
    this.selected = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Material(
      color: selected
          ? type.swatchColor.withValues(alpha: 0.14)
          : palette.cardBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? type.swatchColor : palette.borderSubtle,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: type.swatchColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  type.labelAr,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
