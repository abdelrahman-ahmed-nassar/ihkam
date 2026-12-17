import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/quran_metadata.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/sheet_handle.dart';
import '../data/session_repository.dart';
import '../models/memorization_observation.dart';
import '../models/review_session.dart';
import '../utils/observation_text_helper.dart';
import 'analytics/type_stacked_bar.dart';

/// Quick bottom sheet to name a new review session, pick its [SessionMode],
/// and optionally pick a Surah range before starting.
Future<({String name, SessionMode mode, int? startSurah, int? endSurah})?>
    showStartSessionSheet({
  required BuildContext context,
  required int currentSurah,
}) {
  return showModalBottomSheet<
      ({String name, SessionMode mode, int? startSurah, int? endSurah})>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.of(context).paperBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _StartSessionContent(currentSurah: currentSurah),
  );
}

/// Bottom sheet to edit an existing [ReviewSession]'s name, mode, and Surah range.
Future<({String name, SessionMode mode, int? startSurah, int? endSurah})?>
    showEditSessionSheet({
  required BuildContext context,
  required ReviewSession session,
}) {
  return showModalBottomSheet<
      ({String name, SessionMode mode, int? startSurah, int? endSurah})>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.of(context).paperBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _StartSessionContent(
      currentSurah: session.startSurah ?? 1,
      existingSession: session,
    ),
  );
}

class _StartSessionContent extends StatefulWidget {
  final int currentSurah;
  final ReviewSession? existingSession;

  const _StartSessionContent({
    required this.currentSurah,
    this.existingSession,
  });

  @override
  State<_StartSessionContent> createState() => _StartSessionContentState();
}

class _StartSessionContentState extends State<_StartSessionContent> {
  late final TextEditingController _nameController;
  late final String _dateLabel;
  int? _startSurah;
  int? _endSurah;
  SessionMode _mode = SessionMode.partner;
  bool _userEditedName = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingSession;
    final refDate = existing?.startedAt.toLocal() ?? DateTime.now();
    _dateLabel = '${refDate.day}/${refDate.month}';
    if (existing != null) {
      _startSurah = existing.startSurah;
      _endSurah = existing.endSurah;
      _mode = existing.mode;
      _userEditedName = existing.name != _buildDefaultName();
      _nameController = TextEditingController(text: existing.name);
    } else {
      _startSurah = widget.currentSurah;
      _endSurah = widget.currentSurah;
      _nameController = TextEditingController(text: _buildDefaultName());
    }
  }

  String _buildDefaultName() {
    final start = _startSurah;
    final end = _endSurah;
    if (start == null && end == null) {
      return 'جلسة مراجعة • $_dateLabel';
    }
    if (start == null) {
      return 'حتى ${getSurahNameArabic(end!)} • $_dateLabel';
    }
    if (end == null || end == start) {
      return '${getSurahNameArabic(start)} • $_dateLabel';
    }
    return '${getSurahNameArabic(start)} — ${getSurahNameArabic(end)} • $_dateLabel';
  }

  void _syncDefaultNameIfNotEdited() {
    if (_userEditedName) return;
    _nameController.text = _buildDefaultName();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetHandle(),
              const SizedBox(height: 14),
              Text(
                widget.existingSession != null
                    ? 'تعديل الجلسة'
                    : 'بدء جلسة مراجعة',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: palette.ink,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _nameController,
                textDirection: TextDirection.rtl,
                onChanged: (_) => _userEditedName = true,
                decoration: InputDecoration(
                  labelText: 'اسم الجلسة',
                  filled: true,
                  fillColor: palette.cardBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: palette.borderSubtle),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: palette.borderSubtle),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _SessionModeSelector(
                mode: _mode,
                onChanged: (m) => setState(() => _mode = m),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _SurahDropdown(
                      label: 'من سورة',
                      value: _startSurah,
                      onChanged: (val) => setState(() {
                        _startSurah = val;
                        if (val != null &&
                            (_endSurah == null || _endSurah! < val)) {
                          _endSurah = val;
                        }
                        _syncDefaultNameIfNotEdited();
                      }),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SurahDropdown(
                      label: 'إلى سورة',
                      value: _endSurah,
                      onChanged: (val) => setState(() {
                        _endSurah = val;
                        _syncDefaultNameIfNotEdited();
                      }),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accentGreen,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => Navigator.of(context).pop((
                  name: _nameController.text.trim(),
                  mode: _mode,
                  startSurah: _startSurah,
                  endSurah: _endSurah,
                )),
                child: Text(
                  widget.existingSession != null
                      ? 'حفظ التعديلات'
                      : 'بدء الجلسة',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SurahDropdown extends StatelessWidget {
  final String label;
  final int? value;
  final ValueChanged<int?> onChanged;

  const _SurahDropdown({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return DropdownButtonFormField<int?>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: palette.cardBg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.borderSubtle),
        ),
      ),
      items: [
        const DropdownMenuItem<int?>(
          value: null,
          child: Text('غير محدد'),
        ),
        for (final s in surahMetadata)
          DropdownMenuItem<int?>(
            value: s.id,
            child: Text(
              '${convertToArabicNumber('${s.id}')}. ${s.nameAr}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

/// Shows the summary sheet for an active or completed [ReviewSession].
///
/// Returns `'flashcards'` if the user tapped to launch flashcards for this
/// session, `'ended'` if the active session was ended, or `null`.
Future<String?> showSessionSummarySheet({
  required BuildContext context,
  required ReviewSession session,
  SessionRepository? repository,
  bool filterToActiveSession = false,
  ValueChanged<bool>? onToggleFilterToSession,
  ValueChanged<SessionMode>? onChangeMode,
  ValueChanged<int>? onJumpToPage,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.of(context).paperBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _SessionSummaryContent(
      session: session,
      repository: repository ?? SessionRepository.instance,
      initialFilterToSession: filterToActiveSession,
      onToggleFilterToSession: onToggleFilterToSession,
      onChangeMode: onChangeMode,
      onJumpToPage: onJumpToPage,
    ),
  );
}

class _SessionSummaryContent extends StatefulWidget {
  final ReviewSession session;
  final SessionRepository repository;
  final bool initialFilterToSession;
  final ValueChanged<bool>? onToggleFilterToSession;
  final ValueChanged<SessionMode>? onChangeMode;
  final ValueChanged<int>? onJumpToPage;

  const _SessionSummaryContent({
    required this.session,
    required this.repository,
    required this.initialFilterToSession,
    this.onToggleFilterToSession,
    this.onChangeMode,
    this.onJumpToPage,
  });

  @override
  State<_SessionSummaryContent> createState() => _SessionSummaryContentState();
}

class _SessionSummaryContentState extends State<_SessionSummaryContent> {
  SessionSummary? _summary;
  bool _loading = true;
  late bool _filterToSession;
  late SessionMode _mode;

  @override
  void initState() {
    super.initState();
    _filterToSession = widget.initialFilterToSession;
    _mode = widget.session.mode;
    _load();
  }

  Future<void> _load() async {
    final summary = await widget.repository.getSessionSummary(widget.session);
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _loading = false;
    });
  }

  String _surahRangeLabel() {
    final start = widget.session.startSurah;
    final end = widget.session.endSurah;
    if (start == null) return '';
    if (end == null || end == start) return getSurahNameArabic(start);
    return '${getSurahNameArabic(start)} — ${getSurahNameArabic(end)}';
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final screenHeight = MediaQuery.sizeOf(context).height;
    final summary = _summary;
    final range = _surahRangeLabel();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: (screenHeight * 0.68).clamp(320.0, screenHeight - 48),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SheetHandle(),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.session.name,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: palette.ink,
                            ),
                          ),
                          if (range.isNotEmpty)
                            Text(
                              range,
                              style: TextStyle(
                                fontSize: 13,
                                color: palette.mutedInk,
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.edit_outlined,
                        size: 20,
                        color: palette.mutedInk,
                      ),
                      tooltip: 'تعديل الجلسة',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(context).pop('edit'),
                    ),
                    if (widget.session.isActive)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: palette.accentGreen.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'جلسة نشطة',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: palette.accentGreen,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (widget.session.isActive && widget.onChangeMode != null) ...[
                  _SessionModeSelector(
                    mode: _mode,
                    onChanged: (m) {
                      setState(() => _mode = m);
                      widget.onChangeMode!(m);
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                if (widget.session.isActive &&
                    widget.onToggleFilterToSession != null) ...[
                  Material(
                    color: palette.cardBg,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SwitchListTile.adaptive(
                      dense: true,
                      title: const Text(
                        'عرض مواضع الجلسة الحالية فقط على المصحف',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      value: _filterToSession,
                      activeTrackColor: palette.accentGreen,
                      onChanged: (val) {
                        setState(() => _filterToSession = val);
                        widget.onToggleFilterToSession!(val);
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                if (_loading)
                  Expanded(
                    child: Center(
                      child: CircularProgressIndicator(
                        color: palette.accentGreen,
                      ),
                    ),
                  )
                else if (summary != null) ...[
                  Row(
                    children: [
                      _SummaryKpi(
                        label: 'جديد',
                        value: convertToArabicNumber('${summary.createdCount}'),
                      ),
                      const SizedBox(width: 8),
                      _SummaryKpi(
                        label: 'تكرار',
                        value:
                            convertToArabicNumber('${summary.repeatedCount}'),
                      ),
                      const SizedBox(width: 8),
                      _SummaryKpi(
                        label: 'إتقان',
                        value:
                            convertToArabicNumber('${summary.masteredCount}'),
                      ),
                    ],
                  ),
                  if (summary.byType.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: palette.cardBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TypeStackedBar(byType: summary.byType, height: 8),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 12,
                            runSpacing: 6,
                            children: [
                              for (final type in ObservationType.values)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: type.swatchColor,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      '${type.labelAr}: ${convertToArabicNumber('${summary.byType[type] ?? 0}')}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: palette.ink,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Expanded(
                    child: summary.entries.isEmpty
                        ? Center(
                            child: Text(
                              'لم تُسجل ملاحظات في هذه الجلسة بعد.',
                              style: TextStyle(
                                color: palette.mutedInk,
                                fontSize: 14,
                              ),
                            ),
                          )
                        : ListView.separated(
                            itemCount: summary.entries.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final entry = summary.entries[index];
                              return _SessionEntryCard(
                                entry: entry,
                                onTap: widget.onJumpToPage != null
                                    ? () {
                                        Navigator.of(context).pop();
                                        widget.onJumpToPage!(
                                          entry.observation.pageNumber,
                                        );
                                      }
                                    : null,
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      if (summary.entries.isNotEmpty)
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: palette.accentGreen,
                              side: BorderSide(color: palette.accentGreen),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(Icons.style_outlined, size: 18),
                            label: const Text(
                              'مراجعة بالبطاقات',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: () =>
                                Navigator.of(context).pop('flashcards'),
                          ),
                        ),
                      if (summary.entries.isNotEmpty)
                        const SizedBox(width: 10),
                      if (widget.session.isActive)
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: palette.accentGreen,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () =>
                                Navigator.of(context).pop('ended'),
                            child: const Text(
                              'إنهاء الجلسة',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        )
                      else
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: palette.accentGreen,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(
                              Icons.play_arrow_rounded,
                              size: 18,
                            ),
                            label: const Text(
                              'استئناف الجلسة',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: () =>
                                Navigator.of(context).pop('reopened'),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SessionModeSelector extends StatelessWidget {
  final SessionMode mode;
  final ValueChanged<SessionMode> onChanged;

  const _SessionModeSelector({
    required this.mode,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Row(
        children: [
          for (final m in SessionMode.values)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(m),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: mode == m ? palette.accentGreen : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    m.labelAr,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: mode == m ? FontWeight.w700 : FontWeight.w500,
                      color: mode == m ? Colors.white : palette.ink,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SummaryKpi extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryKpi({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: palette.cardBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: palette.ink,
              ),
            ),
            Text(
              label,
              style: TextStyle(fontSize: 12, color: palette.mutedInk),
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionEntryCard extends StatelessWidget {
  final SessionObservationEntry entry;
  final VoidCallback? onTap;

  const _SessionEntryCard({required this.entry, this.onTap});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final obs = entry.observation;
    final surahName = getSurahNameArabic(obs.start.surah);
    final verseLabel = convertToArabicNumber('${obs.start.verse}');
    final snippet = extractObservationQcfSnippet(obs);

    final note = obs.note?.trim();

    return Material(
      color: palette.cardBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: obs.type.markerColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${obs.type.labelAr} • ${entry.action.labelAr}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: obs.type.swatchColor,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$surahName • آية $verseLabel',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.mutedInk,
                    ),
                  ),
                ],
              ),
              if (snippet.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  snippet,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: qcfPageFont(obs.pageNumber),
                    package: 'qcf_quran',
                    fontSize: 20,
                    color: palette.ink,
                    height: 1.5,
                  ),
                ),
              ],
              if (note != null && note.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  note,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: palette.mutedInk,
                    height: 1.4,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
