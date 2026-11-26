import 'package:flutter/material.dart';
import 'package:qcf_quran_plus/qcf_quran_plus.dart';

const _appName = 'Ihkam';

void main() => runApp(const MushafApp());

class MushafApp extends StatelessWidget {
  const MushafApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: _appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF315947)),
      ),
      home: const MushafScreen(),
    );
  }
}

class MushafScreen extends StatefulWidget {
  const MushafScreen({super.key});

  @override
  State<MushafScreen> createState() => _MushafScreenState();
}

class _MushafScreenState extends State<MushafScreen> {
  static const _samplePages = [1, 2, 3, 42, 604];
  static const _pageCount = totalPagesCount;
  static const _paper = Color(0xFFFFFAEE);

  final _controller = PageController();
  late Future<void> _fonts = _loadFonts();
  int _page = 1;

  Future<void> _loadFonts() async {
    await QcfFontLoader.setupFontsAtStartup(
      onProgress: (_) {},
      mode: FontStorageMode.memoryOnly,
    );
  }

  void _jumpTo(int page) {
    if (_controller.hasClients) {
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
      appBar: AppBar(title: const Text(_appName)),
      body: SafeArea(
        top: false,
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
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Unable to prepare Mushaf fonts.'),
                    TextButton(
                      onPressed: () => setState(() => _fonts = _loadFonts()),
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              );
            }
            return Column(
              children: [
                Expanded(
                  child: QuranPageView(
                    pageController: _controller,
                    highlights: const [],
                    isDarkMode: false,
                    isTajweed: false,
                    enableTwoPageLayout: false,
                    pageBackgroundColor: _paper,
                    onPageChanged: (page) => setState(() => _page = page),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Next page',
                      onPressed: _page < _pageCount
                          ? () => _jumpTo(_page + 1)
                          : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text('Page $_page of $_pageCount'),
                    IconButton(
                      tooltip: 'Previous page',
                      onPressed: _page > 1 ? () => _jumpTo(_page - 1) : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 4,
                  children: [
                    for (final page in _samplePages)
                      ChoiceChip(
                        label: Text('$page'),
                        tooltip: 'Go to page $page',
                        selected: _page == page,
                        showCheckmark: false,
                        onSelected: (_) => _jumpTo(page),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
