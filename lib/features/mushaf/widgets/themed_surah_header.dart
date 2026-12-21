import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

/// Decorative Surah banner frame tinted or filtered to match the active
/// [AppPalette].
class ThemedSurahHeader extends StatelessWidget {
  final int surahNumber;
  final double frameWidth;
  final Color? frameTint;
  final ColorFilter? frameFilter;
  final Color textColor;

  const ThemedSurahHeader({
    super.key,
    required this.surahNumber,
    this.frameWidth = 372.0,
    this.frameTint,
    this.frameFilter,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final fontSize = 29.0 * (frameWidth / 372.0);

    Widget frameImage = Image(
      image: const AssetImage(
        'assets/mainframe.png',
        package: 'qcf_quran',
      ),
      width: frameWidth,
      color: frameTint,
      colorBlendMode: frameTint != null ? BlendMode.modulate : null,
    );

    if (frameTint == null && frameFilter != null) {
      frameImage = RepaintBoundary(
        child: ColorFiltered(
          colorFilter: frameFilter!,
          child: frameImage,
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          frameImage,
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              text: 'surah${surahNumber.toString().padLeft(3, '0')}',
              style: TextStyle(
                fontFamily: SurahFontHelper.fontFamily,
                package: 'qcf_quran',
                fontSize: fontSize,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
