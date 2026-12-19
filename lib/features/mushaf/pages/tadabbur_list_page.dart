import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/qcf_text_helper.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/surah_filter_chip.dart';
import '../data/tadabbur_repository.dart';

/// Full-screen list of saved per-ayah Tadabbur reflections with Surah filter.
class TadabburListPage extends StatefulWidget {
  final TadabburRepository? repository;

  const TadabburListPage({super.key, this.repository});

  @override
  State<TadabburListPage> createState() => _TadabburListPageState();
}

class _TadabburListPageState extends State<TadabburListPage> {
  late final TadabburRepository _repository;
  List<TadabburNote> _notes = const [];
  Map<int, int> _surahCounts = const {};
  int? _selectedSurah;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? TadabburRepository.instance;
    _load();
  }

  Future<void> _load() async {
    final items = await _repository.getAll();
    if (!mounted) return;
    setState(() {
      _notes = items;
      _surahCounts = _countBySurah(items);
      _loading = false;
    });
  }

  Map<int, int> _countBySurah(List<TadabburNote> items) {
    final counts = <int, int>{};
    for (final item in items) {
      counts[item.surah] = (counts[item.surah] ?? 0) + 1;
    }
    return counts;
  }

  Future<void> _deleteNote(TadabburNote note) async {
    await _repository.deleteForAyah(note.surah, note.verse);
    if (!mounted) return;
    setState(() {
      _notes = _notes.where((n) => n.globalAyah != note.globalAyah).toList();
      _surahCounts = _countBySurah(_notes);
      if (_selectedSurah != null && !_surahCounts.containsKey(_selectedSurah)) {
        _selectedSurah = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _selectedSurah == null
        ? _notes
        : _notes.where((n) => n.surah == _selectedSurah).toList();

    final palette = AppColors.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: palette.paperBg,
        appBar: AppBar(
          backgroundColor: palette.paperBg,
          elevation: 0,
          scrolledUnderElevation: 0,
          iconTheme: IconThemeData(color: palette.ink),
          title: Text(
            'التدبر',
            style: TextStyle(
              color: palette.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        body: _loading
            ? Center(
                child: CircularProgressIndicator(color: palette.accentGreen),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_surahCounts.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: SurahFilterChip(
                          selectedSurah: _selectedSurah,
                          surahCounts: _surahCounts,
                          onSelectSurah: (surah) =>
                              setState(() => _selectedSurah = surah),
                        ),
                      ),
                    ),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                'لا توجد تدبرات مسجلة بعد.\nاضغط على رقم الآية في المصحف لإضافة تدبر.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: palette.mutedInk,
                                  fontSize: 15,
                                  height: 1.6,
                                ),
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final item = filtered[index];
                              final pageNumber =
                                  getPageNumber(item.surah, item.verse);
                              return _TadabburListCard(
                                item: item,
                                pageNumber: pageNumber,
                                onTap: () => Navigator.of(context).pop((
                                  pageNumber: pageNumber,
                                  surah: item.surah,
                                  verse: item.verse,
                                )),
                                onDelete: () => _deleteNote(item),
                              );
                            },
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _TadabburListCard extends StatelessWidget {
  final TadabburNote item;
  final int pageNumber;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _TadabburListCard({
    required this.item,
    required this.pageNumber,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final surahName = getSurahNameArabic(item.surah);
    final verseLabel = convertToArabicNumber('${item.verse}');
    final ayahQcf = getVerseQCF(item.surah, item.verse, verseEndSymbol: true);

    return Material(
      color: palette.cardBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    '$surahName • آية $verseLabel',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: palette.accentGreen,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: Icon(
                      Icons.delete_outline,
                      size: 20,
                      color: palette.danger,
                    ),
                    tooltip: 'حذف التدبر',
                    visualDensity: VisualDensity.compact,
                    onPressed: onDelete,
                  ),
                ],
              ),
              if (ayahQcf.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  ayahQcf,
                  maxLines: 2,
                  overflow: TextOverflow.fade,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: qcfPageFont(pageNumber),
                    package: 'qcf_quran',
                    fontSize: 20,
                    color: palette.ink,
                    height: 1.5,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                item.note,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  color: palette.ink,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
