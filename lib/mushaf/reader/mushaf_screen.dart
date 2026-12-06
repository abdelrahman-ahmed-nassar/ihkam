import 'package:flutter/material.dart';
import 'package:qcf_quran_plus/qcf_quran_plus.dart';

import '../index/mushaf_index.dart';
import '../index/mushaf_index_data.dart';
import '../mushaf_location.dart';
import 'reading_status.dart';

class MushafScreen extends StatefulWidget {
  const MushafScreen({super.key});

  @override
  State<MushafScreen> createState() => _MushafScreenState();
}

class _MushafScreenState extends State<MushafScreen> {
  final _controller = PageController(initialPage: 0);
  late Future<void> _fonts = _prepareFonts();
  bool _indexOpen = false;

  Future<void> _prepareFonts() =>
      QcfFontLoader.setupFontsAtStartup(onProgress: (_) {});

  Future<void> _openIndex(MushafLocation location, MushafIndexTab tab) async {
    if (_indexOpen) return;
    _indexOpen = true;
    final page = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (context) => MushafIndex(location: location, initialTab: tab),
      ),
    );
    _indexOpen = false;
    if (mounted && page != null && _controller.hasClients) {
      _controller.jumpToPage(page - 1);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: FutureBuilder<void>(
          future: _fonts,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Preparing Mushaf fonts',
                ),
              );
            }
            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Unable to prepare Mushaf fonts.'),
                    TextButton(
                      onPressed: () => setState(() => _fonts = _prepareFonts()),
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              );
            }
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: QuranPageView(
                pageController: _controller,
                highlights: const [],
                isDarkMode: false,
                isTajweed: false,
                enableTwoPageLayout: false,
                deferNewPages: false,
                pageBackgroundColor: Theme.of(context).colorScheme.surface,
                pageHeaderBuilder: (context, page) {
                  final location = MushafLocation(page);
                  return ReadingStatus(
                    location: location,
                    onOpenIndex: (tab) => _openIndex(location, tab),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
