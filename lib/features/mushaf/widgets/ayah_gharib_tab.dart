import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../data/gharib_repository.dart';

/// Tab content displaying offline word-by-word Gharib al-Quran meanings for
/// `(surah, verse)` from the bundled QUL dataset.
class AyahGharibTab extends StatefulWidget {
  final int surah;
  final int verse;
  final GharibRepository? repository;

  const AyahGharibTab({
    super.key,
    required this.surah,
    required this.verse,
    this.repository,
  });

  @override
  State<AyahGharibTab> createState() => _AyahGharibTabState();
}

class _AyahGharibTabState extends State<AyahGharibTab> {
  late final GharibRepository _repository;

  List<GharibWordEntry> _entries = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? GharibRepository.instance;
    _load();
  }

  @override
  void didUpdateWidget(covariant AyahGharibTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.surah != widget.surah || oldWidget.verse != widget.verse) {
      setState(() {
        _loading = true;
      });
      _load();
    }
  }

  Future<void> _load() async {
    final entries = await _repository.getForAyah(widget.surah, widget.verse);
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);

    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: palette.accentGreen),
            const SizedBox(height: 12),
            Text(
              'جاري تحميل غريب القرآن...',
              style: TextStyle(
                fontSize: 13,
                color: palette.mutedInk,
              ),
            ),
          ],
        ),
      );
    }

    if (_entries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.menu_book_outlined,
                size: 36,
                color: palette.mutedInk,
              ),
              const SizedBox(height: 12),
              Text(
                'لا توجد كلمات غريبة مسجلة في هذه الآية.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: palette.mutedInk,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 9,
            ),
            decoration: BoxDecoration(
              color: palette.cardBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: palette.borderSubtle),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.auto_stories_outlined,
                  size: 18,
                  color: palette.accentGreen,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    GharibRepository.sourceTitleAr,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: palette.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            itemCount: _entries.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, index) {
              final entry = _entries[index];
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: palette.cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (entry.word.isNotEmpty) ...[
                      Text(
                        '﴿${entry.word}﴾',
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: palette.accentGreen,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    SelectableText(
                      entry.meaning,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontSize: 14,
                        color: palette.ink,
                        height: 1.75,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
