import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/quran_metadata.dart';
import '../../../core/theme/app_colors.dart';
import '../data/bookmark_repository.dart';

/// Full-screen list of saved Mushaf page bookmarks.
class BookmarksPage extends StatefulWidget {
  final BookmarkRepository? repository;

  const BookmarksPage({super.key, this.repository});

  @override
  State<BookmarksPage> createState() => _BookmarksPageState();
}

class _BookmarksPageState extends State<BookmarksPage> {
  late final BookmarkRepository _repository;
  List<PageBookmark> _bookmarks = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? BookmarkRepository.instance;
    _load();
  }

  Future<void> _load() async {
    final items = await _repository.getAll();
    if (!mounted) return;
    setState(() {
      _bookmarks = items;
      _loading = false;
    });
  }

  Future<void> _deleteBookmark(PageBookmark bookmark) async {
    await _repository.delete(bookmark.pageNumber);
    if (!mounted) return;
    setState(() {
      _bookmarks = _bookmarks
          .where((b) => b.pageNumber != bookmark.pageNumber)
          .toList();
    });
  }

  Future<void> _editLabel(PageBookmark bookmark) async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _EditBookmarkLabelDialog(
        pageNumber: bookmark.pageNumber,
        initialLabel: bookmark.label ?? '',
      ),
    );
    if (result == null || !mounted) return;
    await _repository.save(pageNumber: bookmark.pageNumber, label: result);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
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
            'العلامات المرجعية',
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
            : _bookmarks.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'لا توجد علامات مرجعية بعد.\nاضغط على أيقونة العلامة أعلى الصفحة لحفظ موضع القراءة.',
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
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: _bookmarks.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final bookmark = _bookmarks[index];
                      final meta = pageMeta(bookmark.pageNumber);
                      final surahName = getSurahNameArabic(meta.startSurah);
                      final pageAr =
                          convertToArabicNumber('${bookmark.pageNumber}');
                      final juzAr = convertToArabicNumber('${meta.juzId}');

                      return Material(
                        color: palette.cardBg,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () =>
                              Navigator.of(context).pop(bookmark.pageNumber),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: palette.borderSubtle),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.bookmark,
                                  color: palette.accentGreen,
                                  size: 24,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        bookmark.label != null &&
                                                bookmark.label!.isNotEmpty
                                            ? bookmark.label!
                                            : 'سورة $surahName',
                                        style: TextStyle(
                                          color: palette.ink,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        bookmark.label != null &&
                                                bookmark.label!.isNotEmpty
                                            ? 'سورة $surahName • صفحة $pageAr • الجزء $juzAr'
                                            : 'صفحة $pageAr • الجزء $juzAr',
                                        style: TextStyle(
                                          color: palette.mutedInk,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'تعديل التسمية',
                                  icon: Icon(
                                    Icons.edit_outlined,
                                    size: 19,
                                    color: palette.mutedInk,
                                  ),
                                  onPressed: () => _editLabel(bookmark),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'حذف العلامة',
                                  icon: Icon(
                                    Icons.delete_outline,
                                    size: 20,
                                    color: palette.mutedInk,
                                  ),
                                  onPressed: () => _deleteBookmark(bookmark),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}

class _EditBookmarkLabelDialog extends StatefulWidget {
  final int pageNumber;
  final String initialLabel;

  const _EditBookmarkLabelDialog({
    required this.pageNumber,
    required this.initialLabel,
  });

  @override
  State<_EditBookmarkLabelDialog> createState() =>
      _EditBookmarkLabelDialogState();
}

class _EditBookmarkLabelDialogState extends State<_EditBookmarkLabelDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialLabel);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        backgroundColor: palette.paperBg,
        title: Text(
          'تسمية العلامة (صفحة ${convertToArabicNumber('${widget.pageNumber}')})',
          style: TextStyle(
            color: palette.ink,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: TextField(
          controller: _controller,
          autofocus: true,
          maxLength: 60,
          decoration: InputDecoration(
            hintText: 'مثال: ورد الفجر، موضع التوقف...',
            hintStyle: TextStyle(color: palette.mutedInk),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'إلغاء',
              style: TextStyle(color: palette.mutedInk),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(_controller.text),
            child: Text(
              'حفظ',
              style: TextStyle(
                color: palette.accentGreen,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
