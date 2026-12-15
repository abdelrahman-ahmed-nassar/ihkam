import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/sheet_handle.dart';
import '../data/tafsir_repository.dart';

/// Tab content displaying online Arabic tafsir for `(surah, verse)` with an
/// edition selector.
class AyahTafsirTab extends StatefulWidget {
  final int surah;
  final int verse;
  final TafsirRepository? repository;

  const AyahTafsirTab({
    super.key,
    required this.surah,
    required this.verse,
    this.repository,
  });

  @override
  State<AyahTafsirTab> createState() => _AyahTafsirTabState();
}

class _AyahTafsirTabState extends State<AyahTafsirTab> {
  late final TafsirRepository _repository;

  TafsirSource _selectedSource = kTafsirSources.first;
  TafsirEntry? _entry;
  bool _loading = true;
  String? _errorMessage;
  bool _isNetworkError = false;
  bool _copiedFeedback = false;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? TafsirRepository.instance;
    _initAndLoad();
  }

  Future<void> _initAndLoad() async {
    final savedSource = await _repository.getSelectedSource();
    if (!mounted) return;
    setState(() {
      _selectedSource = savedSource;
    });
    await _loadTafsir();
  }

  Future<void> _loadTafsir() async {
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _errorMessage = null;
      _isNetworkError = false;
      _copiedFeedback = false;
    });

    try {
      final entry = await _repository.getTafsir(
        source: _selectedSource,
        surah: widget.surah,
        verse: widget.verse,
      );
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _entry = entry;
        _loading = false;
      });
    } on TafsirFetchException catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _entry = null;
        _errorMessage = e.message;
        _isNetworkError = e.isNetworkError;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _entry = null;
        _errorMessage = 'حدث خطأ غير متوقع أثناء تحميل التفسير.';
        _isNetworkError = false;
        _loading = false;
      });
    }
  }

  Future<void> _pickSource() async {
    final palette = AppColors.of(context);
    final picked = await showModalBottomSheet<TafsirSource>(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.paperBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                const SheetHandle(),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    'اختر كتاب التفسير',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: palette.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    itemCount: kTafsirSources.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, index) {
                      final source = kTafsirSources[index];
                      final isSelected = source.id == _selectedSource.id;
                      return Material(
                        color: isSelected
                            ? palette.accentGreen.withValues(alpha: 0.1)
                            : palette.cardBg,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => Navigator.of(ctx).pop(source),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected
                                    ? palette.accentGreen
                                    : palette.borderSubtle,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        source.nameAr,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: palette.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        source.authorAr,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: palette.mutedInk,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (isSelected)
                                  Icon(
                                    Icons.check_circle,
                                    color: palette.accentGreen,
                                    size: 20,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (picked == null || picked.id == _selectedSource.id || !mounted) return;
    setState(() => _selectedSource = picked);
    await _repository.setSelectedSourceId(picked.id);
    await _loadTafsir();
  }

  Future<void> _copyText() async {
    final text = _entry?.text;
    if (text == null || text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _copiedFeedback = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedFeedback = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Material(
                  color: palette.cardBg,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: _pickSource,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: palette.borderSubtle),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.menu_book_outlined,
                            size: 18,
                            color: palette.accentGreen,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _selectedSource.nameAr,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: palette.ink,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 20,
                            color: palette.mutedInk,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (_entry != null && !_loading) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: _copiedFeedback ? 'تم النسخ' : 'نسخ التفسير',
                  onPressed: _copyText,
                  style: IconButton.styleFrom(
                    backgroundColor: palette.cardBg,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(color: palette.borderSubtle),
                    ),
                  ),
                  icon: Icon(
                    _copiedFeedback ? Icons.check : Icons.copy_outlined,
                    size: 18,
                    color: _copiedFeedback
                        ? palette.accentGreen
                        : palette.mutedInk,
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(child: _buildBody(palette)),
      ],
    );
  }

  Widget _buildBody(AppPalette palette) {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: palette.accentGreen),
            const SizedBox(height: 12),
            Text(
              'جاري تحميل التفسير...',
              style: TextStyle(
                fontSize: 13,
                color: palette.mutedInk,
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _isNetworkError
                    ? Icons.cloud_off_outlined
                    : Icons.error_outline,
                size: 36,
                color: palette.mutedInk,
              ),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: palette.ink,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _loadTafsir,
                style: OutlinedButton.styleFrom(
                  foregroundColor: palette.accentGreen,
                  side: BorderSide(color: palette.accentGreen),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text(
                  'إعادة المحاولة',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final entry = _entry;
    if (entry == null) return const SizedBox.shrink();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.borderSubtle),
            ),
            child: SelectableText(
              entry.text,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontSize: 15,
                color: palette.ink,
                height: 1.85,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${_selectedSource.authorAr} • ${_selectedSource.providerLabel}',
            style: TextStyle(
              fontSize: 11,
              color: palette.mutedInk,
            ),
          ),
        ],
      ),
    );
  }
}
