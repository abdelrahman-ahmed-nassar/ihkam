import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/arabic_formatters.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../core/widgets/pill_segmented_control.dart';
import '../data/session_repository.dart';
import '../models/memorization_observation.dart';
import '../models/review_session.dart';
import 'analytics/type_stacked_bar.dart';
import 'session_observation_card.dart';

/// Shows the summary sheet for an active or completed [ReviewSession].
///
/// Returns `'flashcards'` if the user tapped to launch flashcards for this
/// session, `'ended'` if the active session was ended, `'reopened'` if a
/// completed session was resumed, `'edit'` if edit was tapped, or `null`.
Future<String?> showSessionSummarySheet({
  required BuildContext context,
  required ReviewSession session,
  SessionRepository? repository,
  bool filterToActiveSession = false,
  ValueChanged<bool>? onToggleFilterToSession,
  ValueChanged<SessionMode>? onChangeMode,
  ValueChanged<int>? onJumpToPage,
}) {
  return showAppBottomSheet<String>(
    context: context,
    builder: (_) => _SessionSummaryContent(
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

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final summary = _summary;
    final range = ArabicFormatters.surahRangeLabel(
      widget.session.startSurah,
      widget.session.endSurah,
    );

    return AppSheetShell(
      heightFactor: 0.68,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(palette, range),
          const SizedBox(height: 12),
          Expanded(
            child: CustomScrollView(
              slivers: [
                if (widget.session.isActive && widget.onChangeMode != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: PillSegmentedControl<SessionMode>(
                        values: SessionMode.values,
                        selected: _mode,
                        labelOf: (m) => m.labelAr,
                        expandSegments: true,
                        onChanged: (m) {
                          setState(() => _mode = m);
                          widget.onChangeMode!(m);
                        },
                      ),
                    ),
                  ),
                if (widget.session.isActive &&
                    widget.onToggleFilterToSession != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Material(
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
                    ),
                  ),
                if (_loading)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: CircularProgressIndicator(
                        color: palette.accentGreen,
                      ),
                    ),
                  )
                else if (summary != null) ...[
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            _SummaryKpi(
                              label: 'جديد',
                              value: convertToArabicNumber(
                                '${summary.createdCount}',
                              ),
                            ),
                            const SizedBox(width: 8),
                            _SummaryKpi(
                              label: 'تكرار',
                              value: convertToArabicNumber(
                                '${summary.repeatedCount}',
                              ),
                            ),
                            const SizedBox(width: 8),
                            _SummaryKpi(
                              label: 'إتقان',
                              value: convertToArabicNumber(
                                '${summary.masteredCount}',
                              ),
                            ),
                          ],
                        ),
                        if (summary.byType.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _SessionTypeBreakdown(byType: summary.byType),
                        ],
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                  if (summary.entries.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: AppEmptyState(
                        message: 'لم تُسجل ملاحظات في هذه الجلسة بعد.',
                        fontSize: 14,
                      ),
                    )
                  else
                    SliverList.separated(
                      itemCount: summary.entries.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final entry = summary.entries[index];
                        return SessionObservationCard(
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
                ],
              ],
            ),
          ),
          if (!_loading && summary != null) ...[
            const SizedBox(height: 10),
            _SessionFooterActions(
              isActive: widget.session.isActive,
              hasEntries: summary.entries.isNotEmpty,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader(AppPalette palette, String range) {
    return Row(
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
    );
  }
}

class _SessionTypeBreakdown extends StatelessWidget {
  final Map<ObservationType, int> byType;

  const _SessionTypeBreakdown({required this.byType});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.cardBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TypeStackedBar(byType: byType, height: 8),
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
                      '${type.labelAr}: ${convertToArabicNumber('${byType[type] ?? 0}')}',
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
    );
  }
}

class _SessionFooterActions extends StatelessWidget {
  final bool isActive;
  final bool hasEntries;

  const _SessionFooterActions({
    required this.isActive,
    required this.hasEntries,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Row(
      children: [
        if (hasEntries) ...[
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
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              onPressed: () => Navigator.of(context).pop('flashcards'),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: isActive
              ? FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.accentGreen,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop('ended'),
                  child: const Text(
                    'إنهاء الجلسة',
                    style:
                        TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                )
              : FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.accentGreen,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text(
                    'استئناف الجلسة',
                    style:
                        TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  onPressed: () => Navigator.of(context).pop('reopened'),
                ),
        ),
      ],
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
