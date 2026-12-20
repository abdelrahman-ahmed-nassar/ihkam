import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/quran_metadata.dart';
import '../../../core/theme/app_colors.dart';

/// Top HUD bar showing Surah, Page, Juz, settings menu, and page spread/bookmark toggle.
class MushafTopHud extends StatelessWidget {
  final int pageNumber;
  final String surahLabel;
  final String pageLabel;
  final String juzLabel;
  final bool isBookmarked;
  final bool hasActiveSession;
  final int activeSessionCount;
  final bool showTopics;
  final VoidCallback onOpenSettings;
  final VoidCallback? onToggleBookmark;
  final VoidCallback? onTapSessionPill;
  final VoidCallback? onOpenTopicsSheet;
  final void Function(int tabIndex) onOpenIndex;
  final Key? menuButtonKey;
  final Key? indexBarKey;
  final Key? bookmarkButtonKey;

  const MushafTopHud({
    super.key,
    required this.pageNumber,
    required this.surahLabel,
    required this.pageLabel,
    required this.juzLabel,
    this.isBookmarked = false,
    this.hasActiveSession = false,
    this.activeSessionCount = 0,
    this.showTopics = false,
    required this.onOpenSettings,
    this.onToggleBookmark,
    this.onTapSessionPill,
    this.onOpenTopicsSheet,
    required this.onOpenIndex,
    this.menuButtonKey,
    this.indexBarKey,
    this.bookmarkButtonKey,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          children: [
            IconButton(
              key: menuButtonKey,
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
              child: Row(
                key: indexBarKey,
                children: [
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
                ],
              ),
            ),
            if (hasActiveSession) ...[
              const SizedBox(width: 6),
              _ActiveSessionPill(
                count: activeSessionCount,
                onTap: onTapSessionPill,
              ),
            ],
            if (showTopics && onOpenTopicsSheet != null) ...[
              const SizedBox(width: 4),
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                icon: Icon(
                  Icons.palette_outlined,
                  size: 19,
                  color: palette.ink,
                ),
                tooltip: 'موضوعات الصفحة ودليل الألوان',
                onPressed: onOpenTopicsSheet,
              ),
            ],
            const SizedBox(width: 6),
            _PageSpreadBookmarkButton(
              key: bookmarkButtonKey,
              pageNumber: pageNumber,
              isBookmarked: isBookmarked,
              onPressed: onToggleBookmark,
            ),
          ],
        ),
    );
  }
}

class _ActiveSessionPill extends StatelessWidget {
  final int count;
  final VoidCallback? onTap;

  const _ActiveSessionPill({required this.count, this.onTap});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Material(
      color: palette.accentGreen.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: palette.accentGreen,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                convertToArabicNumber('$count'),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: palette.accentGreen,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dual-purpose HUD button showing the current page's spread side (right/left),
/// its page number within the Juz, and whether the page is bookmarked.
class _PageSpreadBookmarkButton extends StatelessWidget {
  final int pageNumber;
  final bool isBookmarked;
  final VoidCallback? onPressed;

  const _PageSpreadBookmarkButton({
    super.key,
    required this.pageNumber,
    required this.isBookmarked,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final juzId = pageMeta(pageNumber).rubJuzId;
    final isOdd = pageNumber.isOdd;

    final rightPage = isOdd ? pageNumber : pageNumber - 1;
    final leftPage = isOdd ? pageNumber + 1 : pageNumber;

    String labelForPage(int p) {
      if (p < 1 || p > totalPagesCount) return '';
      final targetMeta = pageMeta(p);
      if (p != pageNumber && targetMeta.rubJuzId != juzId) return '';
      return convertToArabicNumber('${targetMeta.pageInJuz}');
    }

    Widget buildHalf({
      required String label,
      required bool active,
      required bool isRightHalf,
    }) {
      final radius = isRightHalf
          ? const BorderRadius.only(
              topRight: Radius.circular(3),
              bottomRight: Radius.circular(3),
            )
          : const BorderRadius.only(
              topLeft: Radius.circular(3),
              bottomLeft: Radius.circular(3),
            );
      return Expanded(
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? palette.ink : palette.paperBg,
            borderRadius: radius,
            border: Border.all(
              color: palette.ink,
              width: 1.1,
            ),
          ),
          child: label.isEmpty
              ? null
              : Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10,
                    height: 1.0,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                    color: active ? palette.paperBg : palette.ink,
                  ),
                ),
        ),
      );
    }

    return Tooltip(
      message: isBookmarked ? 'إزالة العلامة' : 'إضافة علامة',
      child: Semantics(
        button: true,
        toggled: isBookmarked,
        label: isBookmarked ? 'إزالة العلامة' : 'إضافة علامة',
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                SizedBox(
                  width: 40,
                  height: 22,
                  child: Directionality(
                    textDirection: TextDirection.rtl,
                    child: Row(
                      children: [
                        buildHalf(
                          label: labelForPage(rightPage),
                          active: isOdd,
                          isRightHalf: true,
                        ),
                        buildHalf(
                          label: labelForPage(leftPage),
                          active: !isOdd,
                          isRightHalf: false,
                        ),
                      ],
                    ),
                  ),
                ),
                if (isBookmarked)
                  Positioned(
                    bottom: -6,
                    right: isOdd ? 1 : null,
                    left: isOdd ? null : 1,
                    child: Icon(
                      Icons.bookmark,
                      size: 13,
                      color: palette.danger,
                    ),
                  ),
              ],
            ),
          ),
        ),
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
