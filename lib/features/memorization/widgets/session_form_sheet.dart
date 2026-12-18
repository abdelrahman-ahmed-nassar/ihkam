import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/quran/quran_metadata.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/pill_segmented_control.dart';
import '../models/review_session.dart';

typedef SessionFormResult = ({
  String name,
  SessionMode mode,
  int? startSurah,
  int? endSurah,
});

/// Quick bottom sheet to name a new review session, pick its [SessionMode],
/// and optionally pick a Surah range before starting.
Future<SessionFormResult?> showStartSessionSheet({
  required BuildContext context,
  required int currentSurah,
}) {
  return showAppBottomSheet<SessionFormResult>(
    context: context,
    builder: (_) => _SessionFormContent(currentSurah: currentSurah),
  );
}

/// Bottom sheet to edit an existing [ReviewSession]'s name, mode, and Surah range.
Future<SessionFormResult?> showEditSessionSheet({
  required BuildContext context,
  required ReviewSession session,
}) {
  return showAppBottomSheet<SessionFormResult>(
    context: context,
    builder: (_) => _SessionFormContent(
      currentSurah: session.startSurah ?? 1,
      existingSession: session,
    ),
  );
}

class _SessionFormContent extends StatefulWidget {
  final int currentSurah;
  final ReviewSession? existingSession;

  const _SessionFormContent({
    required this.currentSurah,
    this.existingSession,
  });

  @override
  State<_SessionFormContent> createState() => _SessionFormContentState();
}

class _SessionFormContentState extends State<_SessionFormContent> {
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
    return AppSheetShell(
      includeKeyboardInset: true,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
          PillSegmentedControl<SessionMode>(
            values: SessionMode.values,
            selected: _mode,
            labelOf: (m) => m.labelAr,
            expandSegments: true,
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
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
