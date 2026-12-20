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

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);

    return Drawer(
      backgroundColor: palette.paperBg,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  if (activeAccount != null && onOpenAccounts != null) ...[
                    _DrawerAccountHeader(
                      palette: palette,
                      account: activeAccount!,
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenAccounts!();
                      },
                    ),
                    Divider(color: palette.borderSubtle, height: 1),
                  ] else ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
                      child: Text(
                        'إحكام',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: palette.ink,
                        ),
                      ),
                    ),
                    Divider(color: palette.borderSubtle, height: 1),
                  ],
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.highlight_outlined,
                              color: palette.ink,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'علامات الإحكام',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: palette.ink,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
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
                          borderRadius: 10,
                        ),
                        if (showTopics) ...[
                          const SizedBox(height: 5),
                          Text(
                            'يُستخدم التسطير تلقائياً مع التفصيل الموضوعي',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: palette.mutedInk,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (displayMode != ObservationDisplayMode.off)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final type in ObservationType.values)
                                _buildTypeFilterChip(palette, type),
                            ],
                          ),
                          if (onToggleGharib != null) ...[
                            const SizedBox(height: 8),
                            _buildGharibToggleRow(palette),
                          ],
                        ],
                      ),
                    ),
                  if (onToggleTopics != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: _buildTopicsToggleRow(palette),
                    ),
                  Divider(color: palette.borderSubtle, height: 8),
                  _buildNavTile(
                    palette: palette,
                    icon: Icons.menu_book_outlined,
                    title: 'الفهرس',
                    onTap: () {
                      Navigator.of(context).pop();
                      onOpenIndex();
                    },
                  ),
                  if (onStartOrOpenSession != null)
                    _buildNavTile(
                      palette: palette,
                      icon: hasActiveSession
                          ? Icons.radio_button_checked
                          : Icons.play_circle_outline,
                      iconColor: hasActiveSession ? palette.accentGreen : null,
                      title: hasActiveSession
                          ? 'الجلسة النشطة${activeSessionName != null ? ': $activeSessionName' : ''}'
                          : 'بدء جلسة مراجعة',
                      onTap: () {
                        Navigator.of(context).pop();
                        onStartOrOpenSession!();
                      },
                    ),
                  if (onOpenSessionsHistory != null)
                    _buildNavTile(
                      palette: palette,
                      icon: Icons.history_rounded,
                      title: 'جلسات المراجعة',
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenSessionsHistory!();
                      },
                    ),
                  _buildNavTile(
                    palette: palette,
                    icon: Icons.bookmarks_outlined,
                    title: 'مواضع الإحكام',
                    onTap: () {
                      Navigator.of(context).pop();
                      onOpenReviewList();
                    },
                  ),
                  _buildNavTile(
                    palette: palette,
                    icon: Icons.bookmark_outline,
                    title: 'العلامات المرجعية',
                    onTap: () {
                      Navigator.of(context).pop();
                      onOpenBookmarks();
                    },
                  ),
                  _buildNavTile(
                    palette: palette,
                    icon: Icons.compare_arrows_outlined,
                    title: 'المتشابهات',
                    onTap: () {
                      Navigator.of(context).pop();
                      onOpenMutashabihat();
                    },
                  ),
                  _buildNavTile(
                    palette: palette,
                    icon: Icons.lightbulb_outline,
                    title: 'التدبر',
                    onTap: () {
                      Navigator.of(context).pop();
                      onOpenTadabbur();
                    },
                  ),
                  if (onOpenTopicsSheet != null)
                    _buildNavTile(
                      palette: palette,
                      icon: Icons.palette_outlined,
                      title: 'موضوعات الصفحة ودليل الألوان',
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenTopicsSheet!();
                      },
                    ),
                  _buildNavTile(
                    palette: palette,
                    icon: Icons.bar_chart_rounded,
                    title: 'الإحصائيات والتحليلات',
                    onTap: () {
                      Navigator.of(context).pop();
                      onOpenAnalytics();
                    },
                  ),
                  _buildNavTile(
                    palette: palette,
                    icon: Icons.style_outlined,
                    title: 'بطاقات المراجعة',
                    onTap: () {
                      Navigator.of(context).pop();
                      onOpenFlashcards();
                    },
                  ),
                  if (onStartTour != null)
                    _buildNavTile(
                      palette: palette,
                      icon: Icons.help_outline_rounded,
                      title: 'جولة تعريفية',
                      onTap: () {
                        Navigator.of(context).pop();
                        onStartTour!();
                      },
                    ),
                ],
              ),
            ),
            Divider(color: palette.borderSubtle, height: 1),
            if (onOpenSettings != null)
              _buildNavTile(
                palette: palette,
                icon: Icons.settings_outlined,
                title: 'إعدادات التطبيق',
                onTap: () {
                  Navigator.of(context).pop();
                  onOpenSettings!();
                },
              ),
            _buildNavTile(
              palette: palette,
              icon: Icons.info_outline,
              title: 'عن التطبيق',
              onTap: () {
                Navigator.of(context).pop();
                onOpenAbout();
              },
            ),
          ],
        ),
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
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        child: Row(
          children: [
            Icon(icon, color: iconColor ?? palette.ink, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
            ),
            Icon(Icons.chevron_left, color: palette.mutedInk, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeFilterChip(AppPalette palette, ObservationType type) {
    final selected = visibleMarkerTypes.contains(type);
    return FilterChip(
      label: Text(
        type.labelAr,
        style: TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? Colors.white : palette.ink,
        ),
      ),
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
      selected: selected,
      selectedColor: type.swatchColor,
      backgroundColor: palette.cardBg,
      showCheckmark: false,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
      side: BorderSide(
        color: selected ? type.swatchColor : palette.borderSubtle,
      ),
      onSelected: (_) => onToggleMarkerType(type),
    );
  }

  Widget _buildGharibToggleRow(AppPalette palette) {
    return _buildFeatureToggleRow(
      palette: palette,
      swatch: GharibRepository.swatchColor,
      title: 'غريب القرآن',
      value: showGharib,
      onToggle: onToggleGharib,
    );
  }

  Widget _buildTopicsToggleRow(AppPalette palette) {
    return _buildFeatureToggleRow(
      palette: palette,
      swatch: TopicsRepository.swatchColor,
      title: 'التفصيل الموضوعي',
      value: showTopics,
      onToggle: onToggleTopics,
    );
  }

  Widget _buildFeatureToggleRow({
    required AppPalette palette,
    required Color swatch,
    required String title,
    required bool value,
    required VoidCallback? onToggle,
  }) {
    return Material(
      color: value ? swatch.withValues(alpha: 0.08) : palette.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: value
              ? swatch.withValues(alpha: 0.45)
              : palette.borderSubtle,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: swatch,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: value ? FontWeight.w700 : FontWeight.w500,
                    color: palette.ink,
                  ),
                ),
              ),
              SizedBox(
                height: 24,
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: Switch.adaptive(
                    value: value,
                    activeTrackColor: swatch,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onChanged: (_) => onToggle?.call(),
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
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: palette.cardBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.borderSubtle),
              ),
              child: Icon(
                Icons.swap_horiz_rounded,
                size: 18,
                color: palette.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
