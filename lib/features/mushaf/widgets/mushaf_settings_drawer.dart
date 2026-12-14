import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Slide-out sidebar for Mushaf display and memorization settings.
class MushafSettingsDrawer extends StatelessWidget {
  final bool showMarkers;
  final ValueChanged<bool> onChangedShowMarkers;
  final VoidCallback onOpenReviewList;
  final VoidCallback onOpenMutashabihat;
  final VoidCallback onOpenTadabbur;
  final VoidCallback onOpenAnalytics;
  final VoidCallback onOpenFlashcards;
  final VoidCallback onOpenAbout;

  const MushafSettingsDrawer({
    super.key,
    required this.showMarkers,
    required this.onChangedShowMarkers,
    required this.onOpenReviewList,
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
                      padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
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
                      padding: EdgeInsets.fromLTRB(20, 16, 20, 6),
                      child: Text(
                        'العرض',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.mutedInk,
                        ),
                      ),
                    ),
                    SwitchListTile.adaptive(
                      value: showMarkers,
                      activeTrackColor: AppColors.accentGreen,
                      secondary: const Icon(
                        Icons.highlight_outlined,
                        color: AppColors.ink,
                      ),
                      title: const Text(
                        'إظهار علامات الإحكام',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                      subtitle: const Text(
                        'عرض مواضع الإحكام المسجلة على المصحف',
                        style:
                            TextStyle(fontSize: 12, color: AppColors.mutedInk),
                      ),
                      onChanged: onChangedShowMarkers,
                    ),
                    const Divider(color: AppColors.borderSubtle, height: 16),
                    ListTile(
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
}
