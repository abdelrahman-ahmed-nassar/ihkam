import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Rounded pill search input with centered text and clear button.
class PillSearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final String query;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const PillSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.query,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      textAlign: TextAlign.center,
      style: const TextStyle(color: AppColors.ink, fontSize: 15),
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(color: AppColors.mutedInk, fontSize: 15),
        prefixIcon: const Icon(Icons.search, color: AppColors.accentGreen),
        suffixIcon: query.isNotEmpty
            ? IconButton(
                icon: const Icon(
                  Icons.close,
                  color: AppColors.mutedInk,
                  size: 20,
                ),
                onPressed: onClear,
              )
            : const SizedBox(width: 48),
        filled: true,
        fillColor: AppColors.paperBg,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: const BorderSide(color: AppColors.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: const BorderSide(color: AppColors.accentGreen),
        ),
      ),
    );
  }
}
