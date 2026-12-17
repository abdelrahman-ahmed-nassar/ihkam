import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/sheet_handle.dart';
import '../models/memorization_observation.dart';
import '../utils/observation_text_helper.dart';
import 'observation_note_field.dart';
import 'observation_type_button.dart';

/// Shows a bottom sheet to record an [ObservationType] and optional note for
/// a selected word range `[a, b]` on [pageNumber].
///
/// When [overlappingObservation] is provided, offers a quick 1-tap action to
/// increment its repeat count instead of creating a duplicate observation.
Future<({ObservationType type, String? note, bool repeatExisting})?>
    showObservationPickerSheet({
  required BuildContext context,
  required int pageNumber,
  required WordPosition a,
  required WordPosition b,
  MemorizationObservation? overlappingObservation,
}) {
  final preview = MemorizationObservation.normalized(
    pageNumber: pageNumber,
    a: a,
    b: b,
    type: ObservationType.mistake,
  );
  final snippet = extractObservationQcfSnippet(preview);

  return showModalBottomSheet<
      ({ObservationType type, String? note, bool repeatExisting})>(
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
    ),
  );
}

class _ObservationPickerContent extends StatefulWidget {
  final int pageNumber;
  final String snippet;
  final MemorizationObservation? overlappingObservation;

  const _ObservationPickerContent({
    required this.pageNumber,
    required this.snippet,
    this.overlappingObservation,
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
    return SafeArea(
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
                'تسجيل موضع',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: palette.ink,
                ),
              ),
              if (widget.overlappingObservation != null) ...[
                const SizedBox(height: 10),
                _RepeatExistingBanner(
                  observation: widget.overlappingObservation!,
                  onTap: () => Navigator.of(context).pop((
                    type: widget.overlappingObservation!.type,
                    note: null,
                    repeatExisting: true,
                  )),
                ),
              ],
              if (widget.snippet.isNotEmpty) ...[
                const SizedBox(height: 8),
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
              ],
              const SizedBox(height: 12),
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
                          (
                            type: type,
                            note: _trimmedNote(),
                            repeatExisting: false,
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
    );
  }
}

class _RepeatExistingBanner extends StatelessWidget {
  final MemorizationObservation observation;
  final VoidCallback onTap;

  const _RepeatExistingBanner({
    required this.observation,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final type = observation.type;
    return Material(
      color: type.gradedMarkerColor(observation.repeatCount),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(Icons.repeat, size: 18, color: type.swatchColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  observation.isMastered
                      ? 'كان متقناً سابقاً (${type.labelAr} • ×${observation.repeatCount}) — إعادة تفعيل وتكرار (+١)'
                      : 'مسجل مسبقاً (${type.labelAr} • ×${observation.repeatCount}) — تسجيل تكرار (+١)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: palette.ink,
                  ),
                ),
              ),
              Icon(Icons.add_circle_outline, size: 18, color: type.swatchColor),
            ],
          ),
        ),
      ),
    );
  }
}
