import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Bottom action bar displayed during Self-Test sessions to reveal the next
/// ayah or hide all ayahs on the current Mushaf page.
class SelfTestControlBar extends StatelessWidget {
  final VoidCallback onRevealNextAyah;
  final VoidCallback onHidePage;

  const SelfTestControlBar({
    super.key,
    required this.onRevealNextAyah,
    required this.onHidePage,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      decoration: BoxDecoration(
        color: palette.paperBg,
        border: Border(top: BorderSide(color: palette.borderSubtle)),
      ),
      child: Row(
        children: [
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: palette.ink,
              side: BorderSide(color: palette.borderSubtle),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.visibility_off_outlined, size: 18),
            label: const Text(
              'إخفاء الصفحة',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            onPressed: onHidePage,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: palette.accentGreen,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.visibility_outlined, size: 19),
              label: const Text(
                'الآية التالية',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              onPressed: onRevealNextAyah,
            ),
          ),
        ],
      ),
    );
  }
}
