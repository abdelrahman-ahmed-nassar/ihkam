import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'mushaf/reader/mushaf_screen.dart';

const _appName = 'إحكام';
const _paper = Color(0xFFFCF7EE);
const _ink = Color(0xFF4A4239);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }
  runApp(const MushafApp());
}

class MushafApp extends StatelessWidget {
  const MushafApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: _appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: _paper,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _ink,
          dynamicSchemeVariant: DynamicSchemeVariant.neutral,
          primary: _ink,
          surface: _paper,
          outlineVariant: const Color(0xFFD5CBBE),
        ),
      ),
      home: const MushafScreen(),
    );
  }
}
