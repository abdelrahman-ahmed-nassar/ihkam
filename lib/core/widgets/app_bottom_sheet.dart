import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'sheet_handle.dart';

/// Opens a themed modal bottom sheet using the app's standard paper surface
/// and 20px top corner radius.
Future<T?> showAppBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool useSafeArea = false,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: useSafeArea,
    backgroundColor: AppColors.of(context).paperBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: builder,
  );
}

/// Standard RTL-aware modal sheet shell with a drag handle and optional fixed
/// height fraction or keyboard-inset padding.
class AppSheetShell extends StatelessWidget {
  final Widget child;
  final double? heightFactor;
  final bool includeKeyboardInset;
  final EdgeInsetsGeometry? padding;

  const AppSheetShell({
    super.key,
    required this.child,
    this.heightFactor,
    this.includeKeyboardInset = false,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset =
        includeKeyboardInset ? MediaQuery.viewInsetsOf(context).bottom : 0.0;
    final screenHeight = MediaQuery.sizeOf(context).height;

    Widget content = child;
    if (padding != null) {
      content = Padding(padding: padding!, child: content);
    }
    if (includeKeyboardInset && heightFactor == null) {
      content = Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: content,
      );
    }

    Widget body = Column(
      mainAxisSize:
          heightFactor != null ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        const SheetHandle(),
        if (heightFactor != null) Expanded(child: content) else content,
      ],
    );

    if (heightFactor != null) {
      final targetHeight = (screenHeight * heightFactor!).clamp(
        240.0,
        screenHeight - 48,
      );
      body = SizedBox(
        height: includeKeyboardInset
            ? targetHeight + bottomInset * 0.5
            : targetHeight,
        child: includeKeyboardInset
            ? Padding(
                padding: EdgeInsets.only(bottom: bottomInset),
                child: body,
              )
            : body,
      );
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        top: false,
        child: body,
      ),
    );
  }
}
