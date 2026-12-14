import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Standard drag handle displayed at the top of modal bottom sheets.
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: AppColors.of(context).borderSubtle,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}
