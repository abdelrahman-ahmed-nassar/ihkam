import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// A pill-shaped segmented control backed by the active [AppPalette].
///
/// Supports both full-width equal segments ([expandSegments]: true) and
/// compact intrinsic-width segments ([compact]: true).
class PillSegmentedControl<T> extends StatelessWidget {
  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onChanged;
  final Set<T>? disabledValues;
  final bool expandSegments;
  final bool compact;
  final double borderRadius;

  const PillSegmentedControl({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onChanged,
    this.disabledValues,
    this.expandSegments = false,
    this.compact = false,
    this.borderRadius = 12,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Row(
        mainAxisSize: expandSegments ? MainAxisSize.max : MainAxisSize.min,
        children: [
          for (final value in values) _buildSegment(palette, value),
        ],
      ),
    );
  }

  Widget _buildSegment(AppPalette palette, T value) {
    final isSelected = value == selected;
    final isDisabled = disabledValues?.contains(value) ?? false;
    final innerRadius = (borderRadius - 3).clamp(4.0, 20.0);
    final child = Material(
      color: isSelected ? palette.accentGreen : Colors.transparent,
      borderRadius: BorderRadius.circular(innerRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(innerRadius),
        onTap: isDisabled ? null : () => onChanged(value),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 8,
            vertical: compact ? 6 : 8,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              labelOf(value),
              textAlign: TextAlign.center,
              maxLines: 1,
              style: TextStyle(
                fontSize: compact ? 12 : 12.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected
                    ? Colors.white
                    : isDisabled
                        ? palette.mutedInk.withValues(alpha: 0.45)
                        : palette.ink,
              ),
            ),
          ),
        ),
      ),
    );
    return expandSegments ? Expanded(child: child) : child;
  }
}
