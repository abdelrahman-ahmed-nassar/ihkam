import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../memorization/models/observation_display_mode.dart';
import '../../memorization/models/observation_type.dart';

/// Slide-out sidebar for Mushaf display and memorization settings.
class MushafSettingsDrawer extends StatelessWidget {
  final ObservationDisplayMode displayMode;
  final ValueChanged<ObservationDisplayMode> onChangedDisplayMode;
  final Set<ObservationType> visibleMarkerTypes;
  final ValueChanged<ObservationType> onToggleMarkerType;
  final VoidCallback onOpenReviewList;
  final VoidCallback onOpenBookmarks;
  final VoidCallback onOpenMutashabihat;
  final VoidCallback onOpenTadabbur;
  final VoidCallback onOpenAnalytics;
  final VoidCallback onOpenFlashcards;
  final VoidCallback onOpenAbout;

  const MushafSettingsDrawer({
    super.key,
    required this.displayMode,
    required this.onChangedDisplayMode,
    required this.visibleMarkerTypes,
    required this.onToggleMarkerType,
    required this.onOpenReviewList,
    required this.onOpenBookmarks,
    required this.onOpenMutashabihat,
    required this.onOpenTadabbur,
    required this.onOpenAnalytics,
    required this.onOpenFlashcards,
    required this.onOpenAbout,
  });

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: AppColors.paperBg,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 14, 20, 10),
                      child: Text(
                        'الإعدادات',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    const Divider(color: AppColors.borderSubtle, height: 1),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 10, 20, 4),
                      child: Text(
                        'العرض',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.mutedInk,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.highlight_outlined,
                                color: AppColors.ink,
                                size: 20,
                              ),
                              SizedBox(width: 10),
                              Text(
                                'علامات الإحكام',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ink,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _buildDisplayModeSelector(),
                        ],
                      ),
                    ),
                    if (displayMode != ObservationDisplayMode.off)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                        child: Row(
                          children: [
                            for (var i = 0;
                                i < ObservationType.values.length;
                                i++) ...[
                              if (i > 0) const SizedBox(width: 6),
                              _buildTypeFilterChip(ObservationType.values[i]),
                            ],
                          ],
                        ),
                      ),
                    const Divider(color: AppColors.borderSubtle, height: 8),
                    ListTile(
                      minTileHeight: 38,
                      visualDensity: VisualDensity.compact,
                      leading: const Icon(
                        Icons.bookmarks_outlined,
                        color: AppColors.ink,
                      ),
                      title: const Text(
                        'مواضع الإحكام',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_left,
                        color: AppColors.mutedInk,
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenReviewList();
                      },
                    ),
                    ListTile(
                      minTileHeight: 38,
                      visualDensity: VisualDensity.compact,
                      leading: const Icon(
                        Icons.bookmark_outline,
                        color: AppColors.ink,
                      ),
                      title: const Text(
                        'العلامات المرجعية',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_left,
                        color: AppColors.mutedInk,
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenBookmarks();
                      },
                    ),
                    ListTile(
                      minTileHeight: 38,
                      visualDensity: VisualDensity.compact,
                      leading: const Icon(
                        Icons.compare_arrows_outlined,
                        color: AppColors.ink,
                      ),
                      title: const Text(
                        'المتشابهات',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_left,
                        color: AppColors.mutedInk,
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenMutashabihat();
                      },
                    ),
                    ListTile(
                      minTileHeight: 38,
                      visualDensity: VisualDensity.compact,
                      leading: const Icon(
                        Icons.lightbulb_outline,
                        color: AppColors.ink,
                      ),
                      title: const Text(
                        'التدبر',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_left,
                        color: AppColors.mutedInk,
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenTadabbur();
                      },
                    ),
                    ListTile(
                      minTileHeight: 38,
                      visualDensity: VisualDensity.compact,
                      leading: const Icon(
                        Icons.bar_chart_rounded,
                        color: AppColors.ink,
                      ),
                      title: const Text(
                        'الإحصائيات والتحليلات',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_left,
                        color: AppColors.mutedInk,
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenAnalytics();
                      },
                    ),
                    ListTile(
                      minTileHeight: 38,
                      visualDensity: VisualDensity.compact,
                      leading: const Icon(
                        Icons.style_outlined,
                        color: AppColors.ink,
                      ),
                      title: const Text(
                        'بطاقات المراجعة',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_left,
                        color: AppColors.mutedInk,
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenFlashcards();
                      },
                    ),
                  ],
                ),
              ),
              const Divider(color: AppColors.borderSubtle, height: 1),
              ListTile(
                visualDensity: VisualDensity.compact,
                leading: const Icon(
                  Icons.info_outline,
                  color: AppColors.ink,
                ),
                title: const Text(
                  'عن التطبيق',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
                trailing: const Icon(
                  Icons.chevron_left,
                  color: AppColors.mutedInk,
                ),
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

  Widget _buildDisplayModeSelector() {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        children: [
          for (final mode in ObservationDisplayMode.values)
            Expanded(
              child: GestureDetector(
                onTap: () => onChangedDisplayMode(mode),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: displayMode == mode
                        ? AppColors.accentGreen
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    mode.labelAr,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: displayMode == mode
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color:
                          displayMode == mode ? Colors.white : AppColors.ink,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTypeFilterChip(ObservationType type) {
    final selected = visibleMarkerTypes.contains(type);
    return FilterChip(
      label: Text(
        type.labelAr,
        style: TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? Colors.white : AppColors.ink,
        ),
      ),
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
      selected: selected,
      selectedColor: type.swatchColor,
      backgroundColor: AppColors.cardBg,
      showCheckmark: false,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
      side: BorderSide(
        color: selected ? type.swatchColor : AppColors.borderSubtle,
      ),
      onSelected: (_) => onToggleMarkerType(type),
    );
  }
}
