import 'package:flutter/material.dart';

import '../../../core/accounts/user_account.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/pill_segmented_control.dart';
import '../../accounts/widgets/account_avatar.dart';
import '../../memorization/models/observation_display_mode.dart';
import '../../memorization/models/observation_type.dart';
import '../data/gharib_repository.dart';
import '../data/topics_repository.dart';

/// Slide-out sidebar for Mushaf display and memorization settings.
class MushafSettingsDrawer extends StatelessWidget {
  final ObservationDisplayMode displayMode;
  final ValueChanged<ObservationDisplayMode> onChangedDisplayMode;
  final Set<ObservationType> visibleMarkerTypes;
  final ValueChanged<ObservationType> onToggleMarkerType;
  final bool showGharib;
  final VoidCallback? onToggleGharib;
  final bool showTopics;
  final VoidCallback? onToggleTopics;
  final VoidCallback? onOpenTopicsSheet;
  final UserAccount? activeAccount;
  final VoidCallback? onOpenAccounts;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onStartOrOpenSession;
  final VoidCallback? onOpenSessionsHistory;
  final bool hasActiveSession;
  final String? activeSessionName;
  final VoidCallback onOpenIndex;
  final VoidCallback onOpenReviewList;
  final VoidCallback onOpenBookmarks;
  final VoidCallback onOpenMutashabihat;
  final VoidCallback onOpenTadabbur;
  final VoidCallback onOpenAnalytics;
  final VoidCallback onOpenFlashcards;
  final VoidCallback onOpenAbout;
  final VoidCallback? onStartTour;

  const MushafSettingsDrawer({
    super.key,
    required this.displayMode,
    required this.onChangedDisplayMode,
    required this.visibleMarkerTypes,
    required this.onToggleMarkerType,
    this.showGharib = false,
    this.onToggleGharib,
    this.showTopics = false,
    this.onToggleTopics,
    this.onOpenTopicsSheet,
    this.activeAccount,
    this.onOpenAccounts,
    this.onOpenSettings,
    this.onStartOrOpenSession,
    this.onOpenSessionsHistory,
    this.hasActiveSession = false,
    this.activeSessionName,
    required this.onOpenIndex,
    required this.onOpenReviewList,
    required this.onOpenBookmarks,
    required this.onOpenMutashabihat,
    required this.onOpenTadabbur,
    required this.onOpenAnalytics,
    required this.onOpenFlashcards,
    required this.onOpenAbout,
    this.onStartTour,
  });

  void _closeAndRun(BuildContext context, VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final drawerWidth =
        (MediaQuery.sizeOf(context).width * 0.84).clamp(288.0, 348.0);

    return Drawer(
      width: drawerWidth,
      backgroundColor: palette.paperBg,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(context, palette),
            Divider(color: palette.borderSubtle, height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                children: [
                  _buildDisplayControlsCard(context, palette),
                  if (onStartOrOpenSession != null) ...[
                    const SizedBox(height: 12),
                    _buildSessionCta(context, palette),
                  ],
                  const SizedBox(height: 14),
                  _buildSectionLabel(palette, 'الوصول السريع'),
                  const SizedBox(height: 6),
                  _buildQuickAccessGrid(context, palette),
                  const SizedBox(height: 14),
                  _buildSectionLabel(palette, 'المراجعة والدراسة'),
                  const SizedBox(height: 6),
                  _buildStudyGroup(context, palette),
                  const SizedBox(height: 14),
                  _buildSectionLabel(palette, 'التطبيق'),
                  const SizedBox(height: 6),
                  _buildAppGroup(context, palette),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, AppPalette palette) {
    if (activeAccount != null && onOpenAccounts != null) {
      return _DrawerAccountHeader(
        palette: palette,
        account: activeAccount!,
        onTap: () => _closeAndRun(context, onOpenAccounts!),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
      child: Text(
        'إحكام',
        style: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w700,
          color: palette.ink,
        ),
      ),
    );
  }

  Widget _buildSectionLabel(AppPalette palette, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: palette.mutedInk,
        ),
      ),
    );
  }

  Widget _buildDisplayControlsCard(BuildContext context, AppPalette palette) {
    final hasLowerRows = (displayMode != ObservationDisplayMode.off &&
            onToggleGharib != null) ||
        onToggleTopics != null ||
        onOpenTopicsSheet != null;

    final lowerRows = <Widget>[
      if (displayMode != ObservationDisplayMode.off && onToggleGharib != null)
        _buildFeatureToggleRow(
          palette: palette,
          swatch: GharibRepository.swatchColor,
          title: 'غريب القرآن',
          value: showGharib,
          onToggle: onToggleGharib,
        ),
      if (onToggleTopics != null)
        _buildFeatureToggleRow(
          palette: palette,
          swatch: TopicsRepository.swatchColor,
          title: 'التفصيل الموضوعي',
          value: showTopics,
          onToggle: onToggleTopics,
        ),
      if (onOpenTopicsSheet != null) _buildTopicsLegendButton(context, palette),
    ];

    return Container(
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(12, 10, 12, hasLowerRows ? 10 : 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.highlight_outlined,
                      color: palette.ink,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'علامات الإحكام',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: palette.ink,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                PillSegmentedControl<ObservationDisplayMode>(
                  values: ObservationDisplayMode.values,
                  selected: displayMode,
                  labelOf: (mode) => mode.labelAr,
                  onChanged: (mode) {
                    if (mode != displayMode) {
                      onChangedDisplayMode(mode);
                    }
                  },
                  disabledValues: showTopics
                      ? const {
                          ObservationDisplayMode.markers,
                          ObservationDisplayMode.textColor,
                        }
                      : null,
                  expandSegments: true,
                  compact: true,
                  borderRadius: 9,
                ),
                if (showTopics) ...[
                  const SizedBox(height: 6),
                  Text(
                    'يُستخدم التسطير تلقائياً مع التفصيل الموضوعي',
                    style: TextStyle(
                      fontSize: 11,
                      color: palette.mutedInk,
                    ),
                  ),
                ],
                if (displayMode != ObservationDisplayMode.off) ...[
                  const SizedBox(height: 8),
                  _buildTypeFilterGrid(palette),
                ],
              ],
            ),
          ),
          for (final row in lowerRows) ...[
            Divider(color: palette.borderSubtle, height: 1),
            row,
          ],
        ],
      ),
    );
  }

  Widget _buildTypeFilterGrid(AppPalette palette) {
    final types = ObservationType.values;
    return Column(
      children: [
        for (var i = 0; i < types.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 6),
          Row(
            children: [
              Expanded(child: _buildTypeFilterTile(palette, types[i])),
              const SizedBox(width: 6),
              Expanded(
                child: i + 1 < types.length
                    ? _buildTypeFilterTile(palette, types[i + 1])
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildTypeFilterTile(AppPalette palette, ObservationType type) {
    final selected = visibleMarkerTypes.contains(type);
    return Material(
      color: selected
          ? type.swatchColor.withValues(alpha: 0.14)
          : palette.paperBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: BorderSide(
          color: selected
              ? type.swatchColor.withValues(alpha: 0.65)
              : palette.borderSubtle,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onToggleMarkerType(type),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: type.swatchColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    type.labelAr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? type.swatchColor : palette.mutedInk,
                    ),
                  ),
                ),
                if (selected)
                  Icon(
                    Icons.check_rounded,
                    size: 15,
                    color: type.swatchColor,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureToggleRow({
    required AppPalette palette,
    required Color swatch,
    required String title,
    required bool value,
    required VoidCallback? onToggle,
  }) {
    return InkWell(
      onTap: onToggle,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 42),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: swatch,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: value ? FontWeight.w700 : FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
              ),
              Transform.scale(
                scale: 0.78,
                alignment: AlignmentDirectional.centerEnd,
                child: Switch.adaptive(
                  value: value,
                  activeTrackColor: swatch,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onChanged: (_) => onToggle?.call(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopicsLegendButton(BuildContext context, AppPalette palette) {
    return InkWell(
      onTap: () => _closeAndRun(context, onOpenTopicsSheet!),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Icon(Icons.palette_outlined, color: palette.mutedInk, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'موضوعات الصفحة ودليل الألوان',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
              ),
              Icon(Icons.chevron_left, color: palette.mutedInk, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSessionCta(BuildContext context, AppPalette palette) {
    final bgColor = hasActiveSession
        ? palette.accentGreen
        : palette.accentGreen.withValues(alpha: 0.12);
    final borderColor = hasActiveSession
        ? palette.accentGreen
        : palette.accentGreen.withValues(alpha: 0.35);
    final fgColor = hasActiveSession ? Colors.white : palette.accentGreen;
    final title = hasActiveSession
        ? 'الجلسة النشطة${activeSessionName != null ? ': $activeSessionName' : ''}'
        : 'بدء جلسة مراجعة';

    return Material(
      color: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _closeAndRun(context, onStartOrOpenSession!),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(
                  hasActiveSession
                      ? Icons.radio_button_checked
                      : Icons.play_circle_filled_rounded,
                  color: fgColor,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: hasActiveSession ? Colors.white : palette.ink,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_left,
                  color: hasActiveSession ? Colors.white : palette.accentGreen,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickAccessGrid(BuildContext context, AppPalette palette) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildQuickTile(
                palette: palette,
                icon: Icons.menu_book_outlined,
                title: 'الفهرس',
                onTap: () => _closeAndRun(context, onOpenIndex),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildQuickTile(
                palette: palette,
                icon: Icons.bookmarks_outlined,
                title: 'مواضع الإحكام',
                onTap: () => _closeAndRun(context, onOpenReviewList),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _buildQuickTile(
                palette: palette,
                icon: Icons.bookmark_outline,
                title: 'العلامات المرجعية',
                onTap: () => _closeAndRun(context, onOpenBookmarks),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildQuickTile(
                palette: palette,
                icon: Icons.style_outlined,
                title: 'بطاقات المراجعة',
                onTap: () => _closeAndRun(context, onOpenFlashcards),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildQuickTile({
    required AppPalette palette,
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return Material(
      color: palette.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: palette.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: palette.accentGreen, size: 20),
                const SizedBox(height: 4),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: palette.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStudyGroup(BuildContext context, AppPalette palette) {
    final items = <_DrawerNavItem>[
      if (onOpenSessionsHistory != null)
        _DrawerNavItem(
          icon: Icons.history_rounded,
          title: 'جلسات المراجعة',
          onTap: () => _closeAndRun(context, onOpenSessionsHistory!),
        ),
      _DrawerNavItem(
        icon: Icons.compare_arrows_outlined,
        title: 'المتشابهات',
        onTap: () => _closeAndRun(context, onOpenMutashabihat),
      ),
      _DrawerNavItem(
        icon: Icons.lightbulb_outline,
        title: 'التدبر',
        onTap: () => _closeAndRun(context, onOpenTadabbur),
      ),
      _DrawerNavItem(
        icon: Icons.bar_chart_rounded,
        title: 'الإحصائيات والتحليلات',
        onTap: () => _closeAndRun(context, onOpenAnalytics),
      ),
    ];

    return _buildNavGroup(palette, items);
  }

  Widget _buildAppGroup(BuildContext context, AppPalette palette) {
    final items = <_DrawerNavItem>[
      if (onOpenSettings != null)
        _DrawerNavItem(
          icon: Icons.settings_outlined,
          title: 'إعدادات التطبيق',
          onTap: () => _closeAndRun(context, onOpenSettings!),
        ),
      if (onStartTour != null)
        _DrawerNavItem(
          icon: Icons.help_outline_rounded,
          title: 'جولة تعريفية',
          onTap: () => _closeAndRun(context, onStartTour!),
        ),
      _DrawerNavItem(
        icon: Icons.info_outline,
        title: 'عن التطبيق',
        onTap: () => _closeAndRun(context, onOpenAbout),
      ),
    ];

    return _buildNavGroup(palette, items);
  }

  Widget _buildNavGroup(AppPalette palette, List<_DrawerNavItem> items) {
    return Container(
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              Divider(
                color: palette.borderSubtle,
                height: 1,
                indent: 14,
                endIndent: 14,
              ),
            _buildNavTile(
              palette: palette,
              icon: items[i].icon,
              title: items[i].title,
              onTap: items[i].onTap,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNavTile({
    required AppPalette palette,
    required IconData icon,
    Color? iconColor,
    required String title,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 46),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Icon(icon, color: iconColor ?? palette.ink, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
              ),
              Icon(Icons.chevron_left, color: palette.mutedInk, size: 19),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrawerNavItem {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _DrawerNavItem({
    required this.icon,
    required this.title,
    required this.onTap,
  });
}

class _DrawerAccountHeader extends StatelessWidget {
  final AppPalette palette;
  final UserAccount account;
  final VoidCallback onTap;

  const _DrawerAccountHeader({
    required this.palette,
    required this.account,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              AccountAvatar(account: account, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  account.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: palette.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: palette.cardBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: palette.borderSubtle),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.swap_horiz_rounded,
                      size: 18,
                      color: palette.ink,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'تبديل',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: palette.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
