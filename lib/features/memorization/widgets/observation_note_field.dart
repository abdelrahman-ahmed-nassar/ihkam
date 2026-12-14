import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class ObservationNoteField extends StatelessWidget {
  final TextEditingController controller;

  const ObservationNoteField({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return TextField(
      controller: controller,
      maxLines: 2,
      minLines: 1,
      textInputAction: TextInputAction.done,
      style: TextStyle(fontSize: 14, color: palette.ink),
      decoration: InputDecoration(
        hintText: 'أضف ملاحظة (اختياري)...',
        hintStyle: TextStyle(fontSize: 14, color: palette.mutedInk),
        filled: true,
        fillColor: palette.cardBg,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.accentGreen),
        ),
      ),
    );
  }
}
