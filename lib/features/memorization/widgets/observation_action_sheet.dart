import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/sheet_handle.dart';
import '../models/memorization_observation.dart';
import '../utils/observation_text_helper.dart';
import 'mutashabihat_link_sheet.dart';
import 'observation_note_field.dart';
import 'observation_type_button.dart';

/// Shows a bottom sheet to edit the type/note of or delete an existing
/// [observation].
Future<void> showObservationActionSheet({
  required BuildContext context,
  required MemorizationObservation observation,
  required Future<void> Function(ObservationType type, String? note) onUpdate,
  required Future<void> Function() onDelete,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.of(context).paperBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _ObservationActionContent(
      observation: observation,
      onUpdate: onUpdate,
      onDelete: onDelete,
    ),
  );
}

class _ObservationActionContent extends StatefulWidget {
  final MemorizationObservation observation;
  final Future<void> Function(ObservationType type, String? note) onUpdate;
  final Future<void> Function() onDelete;

  const _ObservationActionContent({
    required this.observation,
    required this.onUpdate,
    required this.onDelete,
  });

  @override
  State<_ObservationActionContent> createState() =>
      _ObservationActionContentState();
}

class _ObservationActionContentState extends State<_ObservationActionContent> {
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _noteController =
        TextEditingController(text: widget.observation.note ?? '');
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  String? _trimmedNote() {
    final text = _noteController.text.trim();
    return text.isEmpty ? null : text;
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final snippet = extractObservationQcfSnippet(widget.observation);
    final surahName = getSurahNameArabic(widget.observation.start.surah);
    final verseLabel =
        convertToArabicNumber('${widget.observation.start.verse}');
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      child: Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetHandle(),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    '$surahName • آية $verseLabel',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: palette.ink,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: Icon(
                      Icons.delete_outline,
                      color: palette.danger,
                    ),
                    tooltip: 'حذف الموضع',
                    onPressed: () async {
                      Navigator.of(context).pop();
                      await widget.onDelete();
                    },
                  ),
                ],
              ),
              if (snippet.isNotEmpty) ...[
                Text(
                  snippet,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: qcfPageFont(widget.observation.pageNumber),
                    package: 'qcf_quran',
                    fontSize: 22,
                    color: palette.ink,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              ObservationNoteField(controller: _noteController),
              const SizedBox(height: 14),
              Row(
                children: ObservationType.values.map((type) {
                  final selected = type == widget.observation.type;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ObservationTypeButton(
                        type: type,
                        selected: selected,
                        onTap: () async {
                          final note = _trimmedNote();
                          Navigator.of(context).pop();
                          if (!selected || note != widget.observation.note) {
                            await widget.onUpdate(type, note);
                          }
                        },
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              if (widget.observation.type == ObservationType.mutashabihat &&
                  widget.observation.id != null) ...[
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ObservationType.mutashabihat.swatchColor,
                    side: BorderSide(
                      color: ObservationType.mutashabihat.swatchColor
                          .withValues(alpha: 0.5),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.link, size: 18),
                  label: const Text(
                    'إضافة إلى مجموعة متشابهات',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  onPressed: () async {
                    await showMutashabihatLinkSheet(
                      context: context,
                      observation: widget.observation,
                    );
                  },
                ),
                const SizedBox(height: 8),
              ],
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accentGreen,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () async {
                  final note = _trimmedNote();
                  Navigator.of(context).pop();
                  if (note != widget.observation.note) {
                    await widget.onUpdate(widget.observation.type, note);
                  }
                },
                child: const Text('حفظ الملاحظة'),
              ),
            ],
          ),
        ),
    );
  }
}
