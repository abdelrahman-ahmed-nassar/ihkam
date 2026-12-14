import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Top HUD bar showing Surah, Page, Juz, settings menu, and page bookmark toggle.
class MushafTopHud extends StatelessWidget {
  final String surahLabel;
  final String pageLabel;
  final String juzLabel;
  final bool isBookmarked;
  final VoidCallback onOpenSettings;
  final VoidCallback? onToggleBookmark;
  final void Function(int tabIndex) onOpenIndex;

  const MushafTopHud({
    super.key,
    required this.surahLabel,
    required this.pageLabel,
    required this.juzLabel,
    this.isBookmarked = false,
    required this.onOpenSettings,
    this.onToggleBookmark,
    required this.onOpenIndex,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          children: [
            IconButton(
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              icon: Icon(
                Icons.menu,
                size: 20,
                color: palette.ink,
              ),
              tooltip: 'الإعدادات',
              onPressed: onOpenSettings,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: _HudTapItem(
                  label: surahLabel,
                  onTap: () => onOpenIndex(0),
                ),
              ),
            ),
            _HudTapItem(
              label: pageLabel,
              onTap: () => onOpenIndex(2),
            ),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: _HudTapItem(
                  label: juzLabel,
                  onTap: () => onOpenIndex(1),
                ),
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              icon: Icon(
                isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                size: 20,
                color: isBookmarked ? palette.accentGreen : palette.ink,
              ),
              tooltip: isBookmarked ? 'إزالة العلامة' : 'إضافة علامة',
              onPressed: onToggleBookmark,
            ),
          ],
        ),
    );
  }
}

class _HudTapItem extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _HudTapItem({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            color: palette.ink,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
