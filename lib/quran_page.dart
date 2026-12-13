import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

class QuranPage extends StatefulWidget {
  const QuranPage({super.key});

  @override
  State<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends State<QuranPage> {
  /// Reference viewport that `qcf_quran`'s per-page font table and line
  /// heights are calibrated against.
  static const Size _mushafDesignSize = Size(
    392.72727272727275,
    800.7272727272727,
  );

  static const QcfThemeData _mushafTheme = QcfThemeData(
    verseHeight: 2.0,
  );

  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseMediaQuery = MediaQuery.of(context);

    return Scaffold(
      backgroundColor: _mushafTheme.pageBackgroundColor,
      body: SafeArea(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: PageView.builder(
            controller: _pageController,
            itemCount: totalPagesCount,
            onPageChanged: (index) {
              debugPrint('Current page: ${index + 1}');
            },
            itemBuilder: (context, index) {
              return Center(
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: _mushafDesignSize.width,
                    height: _mushafDesignSize.height,
                    child: MediaQuery(
                      data: baseMediaQuery.copyWith(
                        size: _mushafDesignSize,
                        padding: EdgeInsets.zero,
                        viewPadding: EdgeInsets.zero,
                        textScaler: const TextScaler.linear(1),
                      ),
                      child: QcfPage(
                        pageNumber: index + 1,
                        theme: _mushafTheme,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
