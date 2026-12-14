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
    final palette = AppColors.of(context);
    return TextField(
      controller: controller,
      textAlign: TextAlign.center,
      style: TextStyle(color: palette.ink, fontSize: 15),
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: TextStyle(color: palette.mutedInk, fontSize: 15),
        prefixIcon: Icon(Icons.search, color: palette.accentGreen),
        suffixIcon: query.isNotEmpty
            ? IconButton(
                icon: Icon(
                  Icons.close,
                  color: palette.mutedInk,
                  size: 20,
                ),
                onPressed: onClear,
              )
            : const SizedBox(width: 48),
        filled: true,
        fillColor: palette.paperBg,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide(color: palette.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide(color: palette.accentGreen),
        ),
      ),
    );
  }
}
