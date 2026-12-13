import 'package:flutter/material.dart';

import 'quran_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'إحكام',
      debugShowCheckedModeBanner: false,
      home: QuranPage(),
    );
  }
}
