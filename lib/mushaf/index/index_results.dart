import 'package:flutter/material.dart';

import '../arabic_number.dart';
import 'mushaf_index_data.dart';

class IndexResults extends StatefulWidget {
  const IndexResults({super.key, required this.tab, required this.current});

  final MushafIndexTab tab;
  final int current;

  @override
  State<IndexResults> createState() => _IndexResultsState();
}

class _IndexResultsState extends State<IndexResults> {
  static const _pageColumns = 3;
  static const _pageHeight = 62.0;
  static const _pageGap = 8.0;

  final _search = TextEditingController();
  ScrollController? _scroll;

  bool get _isPageGrid => widget.tab == MushafIndexTab.page;

  double _rowHeight(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(20).clamp(20, 60) + 44;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final currentIndex = widget.current - 1;
    final offset = _isPageGrid
        ? (currentIndex ~/ _pageColumns) * (_pageHeight + _pageGap)
        : (currentIndex > 2 ? currentIndex - 2 : 0) * _rowHeight(context);
    _scroll ??= ScrollController(initialScrollOffset: offset);
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll?.dispose();
    super.dispose();
  }

  void _refreshResults() {
    final scroll = _scroll;
    if (scroll != null && scroll.hasClients) scroll.jumpTo(0);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final matches = searchMushafIndex(widget.tab, _search.text);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            controller: _search,
            keyboardType: widget.tab == MushafIndexTab.surah
                ? TextInputType.text
                : TextInputType.number,
            textInputAction: TextInputAction.search,
            onChanged: (_) => _refreshResults(),
            onSubmitted: (_) {
              if (matches.length == 1) {
                Navigator.of(context).pop(matches.single.page);
              }
            },
            decoration: InputDecoration(
              hintText: widget.tab.searchLabel,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'مسح البحث',
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _search.clear();
                        _refreshResults();
                      },
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        Expanded(
          child: CustomScrollView(
            controller: _scroll,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            semanticChildCount: matches.length,
            slivers: [_buildResults(context, matches)],
          ),
        ),
      ],
    );
  }

  Widget _buildResults(BuildContext context, List<MushafIndexEntry> matches) {
    if (matches.isEmpty) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: Text('لا توجد نتائج')),
      );
    }

    final entries = SliverChildBuilderDelegate(
      (context, index) => _buildEntry(context, matches[index]),
      childCount: matches.length,
    );
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      sliver: _isPageGrid
          ? SliverGrid(
              delegate: entries,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: _pageColumns,
                mainAxisExtent: _pageHeight,
                mainAxisSpacing: _pageGap,
                crossAxisSpacing: _pageGap,
              ),
            )
          : SliverFixedExtentList(
              delegate: entries,
              itemExtent: _rowHeight(context),
            ),
    );
  }

  Widget _buildEntry(BuildContext context, MushafIndexEntry entry) {
    final colors = Theme.of(context).colorScheme;
    final selected = entry.number == widget.current;
    final titleWeight = selected ? FontWeight.w600 : null;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide(
        color: selected ? colors.primary : colors.outlineVariant,
        width: selected ? 1.5 : 1,
      ),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: _isPageGrid ? 0 : 6),
      child: Semantics(
        selected: selected,
        child: Material(
          color: colors.surface,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).pop(entry.page),
            child: _isPageGrid
                ? Center(
                    child: Text(
                      entry.title,
                      semanticsLabel: 'الصفحة ${entry.title}',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: titleWeight),
                    ),
                  )
                : Row(
                    children: [
                      if (widget.tab == MushafIndexTab.surah) ...[
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 40,
                          child: Text(
                            arabicNumber(entry.number),
                            style: TextStyle(color: colors.primary),
                          ),
                        ),
                      ] else
                        const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          entry.title,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: titleWeight),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        arabicNumber(entry.page),
                        semanticsLabel: 'الصفحة ${arabicNumber(entry.page)}',
                        style: TextStyle(color: colors.primary),
                      ),
                      const SizedBox(width: 16),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
