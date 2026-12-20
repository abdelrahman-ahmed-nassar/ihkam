import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/qcf_text_helper.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme_controller.dart';
import '../models/word_selection_mode.dart';

/// General application settings page, organized into sections starting with
/// Appearance (`المظهر`).
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final controller = AppThemeController.maybeOf(context);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: palette.paperBg,
        appBar: AppBar(
          backgroundColor: palette.paperBg,
          elevation: 0,
          scrolledUnderElevation: 0,
          iconTheme: IconThemeData(color: palette.ink),
          title: Text(
            'الإعدادات',
            style: TextStyle(
              color: palette.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            if (controller != null) ...[
              _AppearanceSection(
                palette: palette,
                controller: controller,
              ),
              const SizedBox(height: 24),
              _ReadingSection(
                palette: palette,
                controller: controller,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AppearanceSection extends StatelessWidget {
  final AppPalette palette;
  final AppThemeController controller;

  const _AppearanceSection({
    required this.palette,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'المظهر',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: palette.ink,
            ),
          ),
        ),
        const SizedBox(height: 10),
        _ThemePreviewCard(palette: palette),
        const SizedBox(height: 14),
        Material(
          color: palette.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: palette.borderSubtle),
          ),
          child: SwitchListTile.adaptive(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            secondary: Icon(
              Icons.dark_mode_outlined,
              color: palette.ink,
            ),
            title: Text(
              'الوضع الليلي',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: palette.ink,
              ),
            ),
            subtitle: Text(
              'مريح للقراءة في الإضاءة المنخفضة',
              style: TextStyle(
                fontSize: 12,
                color: palette.mutedInk,
              ),
            ),
            activeTrackColor: palette.accentGreen,
            value: controller.isNightMode,
            onChanged: controller.setNightMode,
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'اختر نمطا',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: palette.mutedInk,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < AppThemeStyle.values.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _ThemeSwatchOption(
                  palette: palette,
                  style: AppThemeStyle.values[i],
                  selected: !controller.isNightMode &&
                      controller.style == AppThemeStyle.values[i],
                  onTap: () => controller.setStyle(AppThemeStyle.values[i]),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _ReadingSection extends StatelessWidget {
  final AppPalette palette;
  final AppThemeController controller;

  const _ReadingSection({
    required this.palette,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'القراءة',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: palette.ink,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Material(
          color: palette.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: palette.borderSubtle),
          ),
          child: SwitchListTile.adaptive(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            secondary: Icon(
              Icons.light_mode_outlined,
              color: palette.ink,
            ),
            title: Text(
              'إبقاء الشاشة مضاءة',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: palette.ink,
              ),
            ),
            subtitle: Text(
              'منع إطفاء الشاشة تلقائياً أثناء قراءة المصحف',
              style: TextStyle(
                fontSize: 12,
                color: palette.mutedInk,
              ),
            ),
            activeTrackColor: palette.accentGreen,
            value: controller.keepScreenOn,
            onChanged: controller.setKeepScreenOn,
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'طريقة تحديد الكلمات',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: palette.mutedInk,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Material(
          color: palette.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: palette.borderSubtle),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < WordSelectionMode.values.length; i++) ...[
                if (i > 0)
                  Divider(color: palette.borderSubtle, height: 1, indent: 16, endIndent: 16),
                _WordSelectionOptionTile(
                  palette: palette,
                  mode: WordSelectionMode.values[i],
                  selected:
                      controller.wordSelectionMode == WordSelectionMode.values[i],
                  onTap: () =>
                      controller.setWordSelectionMode(WordSelectionMode.values[i]),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _WordSelectionOptionTile extends StatelessWidget {
  final AppPalette palette;
  final WordSelectionMode mode;
  final bool selected;
  final VoidCallback onTap;

  const _WordSelectionOptionTile({
    required this.palette,
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(
              mode == WordSelectionMode.tapHandles
                  ? Icons.touch_app_outlined
                  : Icons.pan_tool_alt_outlined,
              color: selected ? palette.accentGreen : palette.ink,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    mode.labelAr,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    mode.descriptionAr,
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.mutedInk,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: selected ? palette.accentGreen : palette.mutedInk,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemePreviewCard extends StatelessWidget {
  final AppPalette palette;

  const _ThemePreviewCard({required this.palette});

  @override
  Widget build(BuildContext context) {
    final previewVerse = getVerseQCF(1, 1, verseEndSymbol: true);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: BoxDecoration(
        color: palette.paperBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Column(
        children: [
          Text(
            'معاينة الصفحة',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: palette.mutedInk,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            previewVerse,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: qcfPageFont(1),
              package: 'qcf_quran',
              fontSize: 24,
              height: 1.8,
              color: palette.verseTextColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeSwatchOption extends StatelessWidget {
  final AppPalette palette;
  final AppThemeStyle style;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeSwatchOption({
    required this.palette,
    required this.style,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: style.labelAr,
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: 48,
              decoration: BoxDecoration(
                color: style.swatchColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected ? palette.accentGreen : palette.borderSubtle,
                  width: selected ? 2.2 : 1,
                ),
              ),
              alignment: Alignment.center,
              child: selected
                  ? Icon(
                      Icons.check_rounded,
                      size: 20,
                      color: palette.isDark
                          ? AppPalette.parchment.accentGreen
                          : palette.accentGreen,
                    )
                  : null,
            ),
            const SizedBox(height: 6),
            Text(
              style.labelAr,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? palette.accentGreen : palette.mutedInk,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
