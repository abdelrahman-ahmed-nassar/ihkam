import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/theme/app_colors.dart';
import '../data/observation_repository.dart';
import '../data/session_repository.dart';
import '../models/memorization_observation.dart';
import '../widgets/flashcard_view.dart';
import '../widgets/observation_filter_bar.dart';

/// Simple flashcard browser filtered by Surah and [ObservationType].
class FlashcardsPage extends StatefulWidget {
  final ObservationRepository? repository;
  final SessionRepository? sessionRepository;
  final int? sessionId;
  final String? sessionName;

  const FlashcardsPage({
    super.key,
    this.repository,
    this.sessionRepository,
    this.sessionId,
    this.sessionName,
  });

  @override
  State<FlashcardsPage> createState() => _FlashcardsPageState();
}

class _FlashcardsPageState extends State<FlashcardsPage> {
  late final ObservationRepository _repository;
  late final SessionRepository _sessionRepository;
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
    _repository = widget.repository ?? ObservationRepository.instance;
    _sessionRepository = widget.sessionRepository ?? SessionRepository.instance;
    _load();
  }

  Future<void> _load() async {
    final items = widget.sessionId != null
        ? await _sessionRepository.getObservationsForSession(widget.sessionId!)
        : await _repository.getAllObservations();
    if (!mounted) return;
    _allObservations = items;
    _surahCounts = _countActiveBySurah(items);
    _rebuildDeck();
    setState(() => _loading = false);
  }

  Map<int, int> _countActiveBySurah(List<MemorizationObservation> items) {
    final counts = <int, int>{};
    for (final o in items) {
      if (o.isMastered) continue;
      counts[o.start.surah] = (counts[o.start.surah] ?? 0) + 1;
    }
    return counts;
  }

  void _rebuildDeck() {
    _deck = _allObservations.where((o) {
      if (o.isMastered) return false;
      if (_selectedSurah != null && o.start.surah != _selectedSurah) {
        return false;
      }
      if (_selectedType != null && o.type != _selectedType) {
        return false;
      }
      return true;
    }).toList()
      ..shuffle()
      ..sort((a, b) => b.repeatCount.compareTo(a.repeatCount));
    _revealed = false;
    _index = 0;
  }

  Future<void> _markRepeated(MemorizationObservation current) async {
    final id = current.id;
    if (id == null) return;
    final nextCount = await _repository.incrementRepeatCount(id);
    if (!mounted) return;
    setState(() {
      _allObservations = [
        for (final o in _allObservations)
          if (o.id == id)
            o.copyWith(repeatCount: nextCount, isMastered: false)
          else
            o,
      ];
      _deck[_index] = current.copyWith(repeatCount: nextCount, isMastered: false);
      if (_index < _deck.length - 1) {
        _index++;
        _revealed = false;
      } else {
        _revealed = false;
      }
    });
  }

  Future<void> _markMastered(MemorizationObservation current) async {
    final id = current.id;
    if (id == null) return;
    await _repository.setMastered(id, true);
    if (!mounted) return;
    setState(() {
      _allObservations = [
        for (final o in _allObservations)
          if (o.id == id) o.copyWith(isMastered: true) else o,
      ];
      _surahCounts = _countActiveBySurah(_allObservations);
      _deck.removeAt(_index);
      if (_index >= _deck.length && _deck.isNotEmpty) {
        _index = _deck.length - 1;
      }
      _revealed = false;
    });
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
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.sessionName != null
              ? 'بطاقات: ${widget.sessionName}'
              : 'بطاقات المراجعة',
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
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.of(context).accentGreen,
                    ),
                  ),
                ),
              ),
          ],
        ),
        body: _loading
            ? Center(
                child: CircularProgressIndicator(
                  color: AppColors.of(context).accentGreen,
                ),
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
    );
  }

  Widget _buildDeckBody() {
    final palette = AppColors.of(context);
    if (_allObservations.isEmpty) {
      return Center(
        child: Text(
          'لا توجد مواضع إحكام مسجلة بعد.\nسجّل مواضع الإحكام على المصحف لبدء البطاقات.',
          textAlign: TextAlign.center,
          style: TextStyle(color: palette.mutedInk, fontSize: 15, height: 1.6),
        ),
      );
    }

    if (_deck.isEmpty) {
      final hasOnlyMastered = _selectedType == null &&
          _selectedSurah == null &&
          _allObservations.every((o) => o.isMastered);
      return Center(
        child: Text(
          hasOnlyMastered
              ? 'أحسنت! تم إتقان جميع مواضع الإحكام الحالية.'
              : 'لا توجد بطاقات مطابقة للتصفية الحالية',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: palette.mutedInk,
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
        if (_revealed) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: current.type.swatchColor,
                    side: BorderSide(
                      color: current.type.swatchColor.withValues(alpha: 0.4),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.repeat, size: 18),
                  label: Text(
                    'تكرر (+١) • ×${convertToArabicNumber('${current.repeatCount}')}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: () => _markRepeated(current),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: palette.accentGreen,
                    side: BorderSide(
                      color: palette.accentGreen.withValues(alpha: 0.5),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: const Text(
                    'أُتقنتها',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  onPressed: () => _markMastered(current),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: palette.ink,
                  side: BorderSide(color: palette.borderSubtle),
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
                  backgroundColor: palette.accentGreen,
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
                  foregroundColor: palette.ink,
                  side: BorderSide(color: palette.borderSubtle),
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
