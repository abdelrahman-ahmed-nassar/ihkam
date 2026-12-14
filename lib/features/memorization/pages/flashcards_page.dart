import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/theme/app_colors.dart';
import '../data/observation_repository.dart';
import '../models/memorization_observation.dart';
import '../widgets/flashcard_view.dart';
import '../widgets/observation_filter_bar.dart';

/// Simple flashcard browser filtered by Surah and [ObservationType].
class FlashcardsPage extends StatefulWidget {
  const FlashcardsPage({super.key});

  @override
  State<FlashcardsPage> createState() => _FlashcardsPageState();
}

class _FlashcardsPageState extends State<FlashcardsPage> {
  List<MemorizationObservation> _allObservations = const [];
  List<MemorizationObservation> _deck = const [];
  Map<int, int> _surahCounts = const {};
  ObservationType? _selectedType;
  int? _selectedSurah;
  bool _loading = true;
  bool _revealed = false;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await ObservationRepository.instance.getAllObservations();
    if (!mounted) return;
    final counts = <int, int>{};
    for (final o in items) {
      counts[o.start.surah] = (counts[o.start.surah] ?? 0) + 1;
    }
    _allObservations = items;
    _surahCounts = counts;
    _rebuildDeck();
    setState(() => _loading = false);
  }

  void _rebuildDeck() {
    _deck = _allObservations.where((o) {
      if (_selectedSurah != null && o.start.surah != _selectedSurah) {
        return false;
      }
      if (_selectedType != null && o.type != _selectedType) {
        return false;
      }
      return true;
    }).toList()
      ..shuffle();
    _revealed = false;
    _index = 0;
  }

  void _goTo(int nextIndex) {
    if (nextIndex < 0 || nextIndex >= _deck.length) return;
    setState(() {
      _index = nextIndex;
      _revealed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.paperBg,
        appBar: AppBar(
          backgroundColor: AppColors.paperBg,
          foregroundColor: AppColors.ink,
          elevation: 0,
          title: const Text(
            'بطاقات المراجعة',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          actions: [
            if (_deck.length > 1)
              IconButton(
                icon: const Icon(Icons.shuffle),
                tooltip: 'خلط البطاقات',
                onPressed: () => setState(_rebuildDeck),
              ),
            if (_deck.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Center(
                  child: Text(
                    '${convertToArabicNumber('${_index + 1}')} / ${convertToArabicNumber('${_deck.length}')}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.accentGreen,
                    ),
                  ),
                ),
              ),
          ],
        ),
        body: _loading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.accentGreen),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ObservationFilterBar(
                    selectedType: _selectedType,
                    onSelectType: (t) => setState(() {
                      _selectedType = t;
                      _rebuildDeck();
                    }),
                    selectedSurah: _selectedSurah,
                    surahCounts: _surahCounts,
                    onSelectSurah: (s) => setState(() {
                      _selectedSurah = s;
                      _rebuildDeck();
                    }),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                      child: _buildDeckBody(),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildDeckBody() {
    if (_allObservations.isEmpty) {
      return const Center(
        child: Text(
          'لا توجد مواضع إحكام مسجلة بعد.\nسجّل مواضع الإحكام على المصحف لبدء البطاقات.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.mutedInk, fontSize: 15, height: 1.6),
        ),
      );
    }

    if (_deck.isEmpty) {
      return const Center(
        child: Text(
          'لا توجد بطاقات مطابقة للتصفية الحالية',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: AppColors.mutedInk,
          ),
        ),
      );
    }

    final current = _deck[_index];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: FlashcardView(
            observation: current,
            revealed: _revealed,
            onToggleReveal: () => setState(() => _revealed = !_revealed),
            onOpenInMushaf: () => Navigator.of(context).pop(current.pageNumber),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.ink,
                  side: const BorderSide(color: AppColors.borderSubtle),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _index > 0 ? () => _goTo(_index - 1) : null,
                child: const Text(
                  'السابق',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accentGreen,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => setState(() => _revealed = !_revealed),
                child: Text(
                  _revealed ? 'إخفاء الإجابة' : 'إظهار الإجابة',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.ink,
                  side: const BorderSide(color: AppColors.borderSubtle),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed:
                    _index < _deck.length - 1 ? () => _goTo(_index + 1) : null,
                child: const Text(
                  'التالي',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
