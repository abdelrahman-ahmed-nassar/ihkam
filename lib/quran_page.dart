import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:qcf_quran/qcf_quran.dart';
import 'package:shared_preferences/shared_preferences.dart';

class QuranPage extends StatelessWidget {
  static const lastPageKey = 'last_read_page';

  final int initialPageNumber;

  const QuranPage({super.key, this.initialPageNumber = 1});

  static int clampPage(int? page) => (page ?? 1).clamp(1, totalPagesCount);

  Future<void> _savePage(int page) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(lastPageKey, page);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageviewQuran(
        initialPageNumber: clampPage(initialPageNumber),
        sp: 1.sp,
        h: 1.h,
        theme: const QcfThemeData(verseHeight: 2.0),
        onPageChanged: _savePage,
      ),
    );
  }
}
