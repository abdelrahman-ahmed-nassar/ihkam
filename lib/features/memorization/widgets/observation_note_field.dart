import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class ObservationNoteField extends StatelessWidget {
  final TextEditingController controller;

  const ObservationNoteField({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLines: 2,
      minLines: 1,
      textInputAction: TextInputAction.done,
      style: const TextStyle(fontSize: 14, color: AppColors.ink),
      decoration: InputDecoration(
        hintText: 'أضف ملاحظة (اختياري)...',
        hintStyle: const TextStyle(fontSize: 14, color: AppColors.mutedInk),
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.accentGreen),
        ),
      ),
    );
  }
}
