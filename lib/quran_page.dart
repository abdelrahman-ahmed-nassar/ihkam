import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:qcf_quran/qcf_quran.dart';

class QuranPage extends StatelessWidget {
  const QuranPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageviewQuran(
        initialPageNumber: 1,
        sp: 1.sp,
        h: 1.h,
        onPageChanged: (page) {
          debugPrint('Current page: $page');
        },
      ),
    );
  }
}
