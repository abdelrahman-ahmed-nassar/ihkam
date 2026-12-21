import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/sheet_handle.dart';
import '../models/memorization_observation.dart';
import '../utils/observation_text_helper.dart';
import 'observation_note_field.dart';
import 'observation_type_button.dart';

/// Outcome returned by [showObservationPickerSheet].
sealed class ObservationPickerResult {
  const ObservationPickerResult();
}

/// User chose to record a new observation with [type] and optional [note].
final class CreateObservationResult extends ObservationPickerResult {
  final ObservationType type;
  final String? note;

  const CreateObservationResult({required this.type, this.note});
}

/// User chose to increment the repeat count of the overlapping observation.
final class RepeatExistingObservationResult extends ObservationPickerResult {
  const RepeatExistingObservationResult();
}

/// User chose to toggle the mastered state of the overlapping observation.
final class ToggleMasteredExistingObservationResult
    extends ObservationPickerResult {
  const ToggleMasteredExistingObservationResult();
}

/// User chose to open the full edit sheet for the overlapping observation.
final class EditExistingObservationResult extends ObservationPickerResult {
  const EditExistingObservationResult();
}

/// User chose to delete the overlapping observation.
final class DeleteExistingObservationResult extends ObservationPickerResult {
  const DeleteExistingObservationResult();
}

/// Shows a bottom sheet to record an [ObservationType] and optional note for
/// a selected word range `[a, b]` on [pageNumber].
///
/// When [overlappingObservation] is provided, displays the existing observation
/// in a dedicated section with actions (repeat, master toggle, edit, delete)
/// clearly separated from creating a new observation.
Future<ObservationPickerResult?> showObservationPickerSheet({
  required BuildContext context,
  required int pageNumber,
  required WordPosition a,
  required WordPosition b,
  MemorizationObservation? overlappingObservation,
  bool canToggleMastered = true,
}) {
  final preview = MemorizationObservation.normalized(
    pageNumber: pageNumber,
    a: a,
    b: b,
    type: ObservationType.mistake,
  );
  final snippet = extractObservationQcfSnippet(preview);

  return showModalBottomSheet<ObservationPickerResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.of(context).paperBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _ObservationPickerContent(
      pageNumber: pageNumber,
      snippet: snippet,
      overlappingObservation: overlappingObservation,
      canToggleMastered: canToggleMastered,
    ),
  );
}

class _ObservationPickerContent extends StatefulWidget {
  final int pageNumber;
  final String snippet;
  final MemorizationObservation? overlappingObservation;
  final bool canToggleMastered;

  const _ObservationPickerContent({
    required this.pageNumber,
    required this.snippet,
    this.overlappingObservation,
    required this.canToggleMastered,
  });

  @override
  State<_ObservationPickerContent> createState() =>
      _ObservationPickerContentState();
}

class _ObservationPickerContentState extends State<_ObservationPickerContent> {
  final _noteController = TextEditingController();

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
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final overlap = widget.overlappingObservation;
    final existingSnippet =
        overlap != null ? extractObservationQcfSnippet(overlap) : '';
    final showNewSnippet = widget.snippet.isNotEmpty &&
        (overlap == null || widget.snippet != existingSnippet);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SheetHandle(),
                const SizedBox(height: 14),
                if (overlap != null) ...[
                  Text(
                    'موضع مسجل مسبقاً',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _ExistingObservationSection(
                    observation: overlap,
                    snippet: existingSnippet,
                    canToggleMastered: widget.canToggleMastered,
                    onRepeat: () => Navigator.of(context)
                        .pop(const RepeatExistingObservationResult()),
                    onToggleMastered: () => Navigator.of(context)
                        .pop(const ToggleMasteredExistingObservationResult()),
                    onEdit: () => Navigator.of(context)
                        .pop(const EditExistingObservationResult()),
                    onDelete: () => Navigator.of(context)
                        .pop(const DeleteExistingObservationResult()),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(child: Divider(color: palette.borderSubtle)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          'أو تسجيل موضع جديد',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: palette.mutedInk,
                          ),
                        ),
                      ),
                      Expanded(child: Divider(color: palette.borderSubtle)),
                    ],
                  ),
                  const SizedBox(height: 12),
                ] else ...[
                  Text(
                    'تسجيل موضع',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: palette.ink,
                    ),
                  ),
                ],
                if (showNewSnippet) ...[
                  SizedBox(height: overlap != null ? 0 : 8),
                  Text(
                    widget.snippet,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: qcfPageFont(widget.pageNumber),
                      package: 'qcf_quran',
                      fontSize: 22,
                      color: palette.ink,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 12),
                ] else if (overlap == null) ...[
                  const SizedBox(height: 12),
                ],
                ObservationNoteField(controller: _noteController),
                const SizedBox(height: 14),
                Row(
                  children: ObservationType.values.map((type) {
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ObservationTypeButton(
                          type: type,
                          onTap: () => Navigator.of(context).pop(
                            CreateObservationResult(
                              type: type,
                              note: _trimmedNote(),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ExistingObservationSection extends StatelessWidget {
  final MemorizationObservation observation;
  final String snippet;
  final bool canToggleMastered;
  final VoidCallback onRepeat;
  final VoidCallback onToggleMastered;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ExistingObservationSection({
    required this.observation,
    required this.snippet,
    required this.canToggleMastered,
    required this.onRepeat,
    required this.onToggleMastered,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final type = observation.type;
    final surahName = getSurahNameArabic(observation.start.surah);
    final verseLabel = convertToArabicNumber('${observation.start.verse}');
    final note = observation.note?.trim();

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
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: type.gradedMarkerColor(observation.repeatCount),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${type.labelAr} • ×${observation.repeatCount}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: type.swatchColor,
                  ),
                ),
              ),
              if (observation.isMastered) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: palette.accentGreen.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'متقن',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: palette.accentGreen,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$surahName • آية $verseLabel',
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: palette.mutedInk,
                  ),
                ),
              ),
            ],
          ),
          if (snippet.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              snippet,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: qcfPageFont(observation.pageNumber),
                package: 'qcf_quran',
                fontSize: 21,
                color: palette.ink,
                height: 1.55,
              ),
            ),
          ],
          if (note != null && note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  Icons.notes_rounded,
                  size: 14,
                  color: palette.accentGreen,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: palette.mutedInk,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Material(
            color: type.gradedMarkerColor(observation.repeatCount),
            borderRadius: BorderRadius.circular(11),
            child: InkWell(
              borderRadius: BorderRadius.circular(11),
              onTap: onRepeat,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: type.swatchColor.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.repeat_rounded, size: 18, color: type.swatchColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        observation.isMastered
                            ? 'إعادة تفعيل وتسجيل تكرار (+١)'
                            : 'تسجيل تكرار (+١)',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: palette.ink,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.add_circle_outline,
                      size: 18,
                      color: type.swatchColor,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              if (canToggleMastered) ...[
                Expanded(
                  child: _ExistingActionButton(
                    icon: observation.isMastered
                        ? Icons.check_circle
                        : Icons.check_circle_outline,
                    label: observation.isMastered
                        ? 'إعادة للمراجعة'
                        : 'تم الإتقان',
                    color: palette.accentGreen,
                    onTap: onToggleMastered,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: _ExistingActionButton(
                  icon: Icons.edit_outlined,
                  label: 'تعديل',
                  color: palette.ink,
                  onTap: onEdit,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ExistingActionButton(
                  icon: Icons.delete_outline,
                  label: 'حذف',
                  color: palette.danger,
                  onTap: onDelete,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExistingActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ExistingActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Material(
      color: palette.paperBg,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: palette.borderSubtle),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 5),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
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
