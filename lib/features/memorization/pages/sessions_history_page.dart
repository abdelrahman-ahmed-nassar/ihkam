import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart';

import '../../../core/theme/app_colors.dart';
import '../data/session_repository.dart';
import '../models/review_session.dart';
import '../utils/observation_text_helper.dart';
import '../widgets/session_sheets.dart';
import 'flashcards_page.dart';

/// Dedicated history page with two tabs: named [ReviewSession]s and the
/// automatic Daily Log grouped by calendar date.
class SessionsHistoryPage extends StatefulWidget {
  final SessionRepository? repository;

  const SessionsHistoryPage({super.key, this.repository});

  @override
  State<SessionsHistoryPage> createState() => _SessionsHistoryPageState();
}

class _SessionsHistoryPageState extends State<SessionsHistoryPage> {
  late final SessionRepository _repository;
  List<SessionListItem> _sessions = const [];
  List<DailyLogGroup> _dailyGroups = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? SessionRepository.instance;
    _load();
  }

  Future<void> _load() async {
    final results = await Future.wait([
      _repository.getAllSessions(),
      _repository.getDailyLog(),
    ]);
    if (!mounted) return;
    setState(() {
      _sessions = results[0] as List<SessionListItem>;
      _dailyGroups = results[1] as List<DailyLogGroup>;
      _loading = false;
    });
  }

  Future<void> _openSessionSummary(ReviewSession session) async {
    final action = await showSessionSummarySheet(
      context: context,
      session: session,
      repository: _repository,
      onJumpToPage: (page) {
        if (mounted) Navigator.of(context).pop(page);
      },
    );
    if (!mounted) return;
    if (action == 'ended') {
      await _repository.endSession(session.id);
      await _load();
    } else if (action == 'edit') {
      await _editSession(session);
    } else if (action == 'reopened') {
      await _repository.reopenSession(session.id);
      if (!mounted) return;
      final targetPage = session.startSurah != null
          ? getPageNumber(session.startSurah!, 1)
          : null;
      Navigator.of(context).pop(targetPage);
    } else if (action == 'flashcards') {
      final page = await Navigator.of(context).push<int>(
        MaterialPageRoute(
          builder: (_) => FlashcardsPage(
            sessionRepository: _repository,
            sessionId: session.id,
            sessionName: session.name,
          ),
        ),
      );
      if (page != null && mounted) {
        Navigator.of(context).pop(page);
      } else if (mounted) {
        await _load();
      }
    }
  }

  Future<void> _editSession(ReviewSession session) async {
    final result = await showEditSessionSheet(
      context: context,
      session: session,
    );
    if (!mounted || result == null) return;
    await _repository.updateSession(
      session.id,
      name: result.name,
      mode: result.mode,
      startSurah: result.startSurah,
      endSurah: result.endSurah,
    );
    await _load();
  }

  Future<void> _deleteSession(ReviewSession session) async {
    await _repository.deleteSession(session.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          backgroundColor: palette.paperBg,
          appBar: AppBar(
            backgroundColor: palette.paperBg,
            elevation: 0,
            scrolledUnderElevation: 0,
            iconTheme: IconThemeData(color: palette.ink),
            title: Text(
              'الجلسات والسجل',
              style: TextStyle(
                color: palette.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
            bottom: TabBar(
              labelColor: palette.accentGreen,
              unselectedLabelColor: palette.mutedInk,
              indicatorColor: palette.accentGreen,
              dividerColor: palette.borderSubtle,
              labelStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
              tabs: const [
                Tab(text: 'الجلسات'),
                Tab(text: 'السجل اليومي'),
              ],
            ),
          ),
          body: _loading
              ? Center(
                  child: CircularProgressIndicator(color: palette.accentGreen),
                )
              : TabBarView(
                  children: [
                    _SessionsTab(
                      sessions: _sessions,
                      onTapSession: _openSessionSummary,
                      onEditSession: _editSession,
                      onDeleteSession: _deleteSession,
                    ),
                    _DailyLogTab(
                      groups: _dailyGroups,
                      onJumpToPage: (page) => Navigator.of(context).pop(page),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _SessionsTab extends StatelessWidget {
  final List<SessionListItem> sessions;
  final ValueChanged<ReviewSession> onTapSession;
  final ValueChanged<ReviewSession> onEditSession;
  final ValueChanged<ReviewSession> onDeleteSession;

  const _SessionsTab({
    required this.sessions,
    required this.onTapSession,
    required this.onEditSession,
    required this.onDeleteSession,
  });

  String _rangeLabel(ReviewSession s) {
    final start = s.startSurah;
    final end = s.endSurah;
    if (start == null) return '';
    if (end == null || end == start) return getSurahNameArabic(start);
    return '${getSurahNameArabic(start)} — ${getSurahNameArabic(end)}';
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    if (sessions.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'لا توجد جلسات مسجلة بعد.\nيمكنك بدء جلسة مراجعة من القائمة الجانبية.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.mutedInk,
              fontSize: 15,
              height: 1.6,
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      itemCount: sessions.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = sessions[index];
        final s = item.session;
        final range = _rangeLabel(s);
        final local = s.startedAt.toLocal();
        final dateStr =
            '${convertToArabicNumber('${local.year}')}/${convertToArabicNumber('${local.month}')}/${convertToArabicNumber('${local.day}')}';

        return Material(
          color: palette.cardBg,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => onTapSession(s),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                s.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: palette.ink,
                                ),
                              ),
                            ),
                            if (s.isActive)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.accentGreen
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'نشطة',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: palette.accentGreen,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            dateStr,
                            if (range.isNotEmpty) range,
                            '${convertToArabicNumber('${item.uniqueObservationCount}')} مواضع',
                          ].join(' • '),
                          style: TextStyle(
                            fontSize: 12.5,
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
                    onPressed: () => onEditSession(s),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.delete_outline,
                      size: 20,
                      color: palette.mutedInk,
                    ),
                    tooltip: 'حذف الجلسة',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onDeleteSession(s),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DailyLogTab extends StatelessWidget {
  final List<DailyLogGroup> groups;
  final ValueChanged<int> onJumpToPage;

  const _DailyLogTab({
    required this.groups,
    required this.onJumpToPage,
  });

  String _formatDateLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'اليوم';
    if (diff == 1) return 'أمس';
    return '${convertToArabicNumber('${date.year}')}/${convertToArabicNumber('${date.month}')}/${convertToArabicNumber('${date.day}')}';
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    if (groups.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'لا توجد أنشطة مسجلة بعد.\nسجّل مواضع الإحكام أو راجعها ليظهر سجلّك اليومي هنا.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.mutedInk,
              fontSize: 15,
              height: 1.6,
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      itemCount: groups.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, index) {
        final group = groups[index];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  _formatDateLabel(group.date),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: palette.ink,
                  ),
                ),
                const Spacer(),
                Text(
                  'جديد ${convertToArabicNumber('${group.createdCount}')} • تكرار ${convertToArabicNumber('${group.repeatedCount}')} • إتقان ${convertToArabicNumber('${group.masteredCount}')}',
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.mutedInk,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: palette.cardBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < group.entries.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        indent: 12,
                        endIndent: 12,
                        color: palette.borderSubtle,
                      ),
                    _DailyEntryRow(
                      entry: group.entries[i],
                      onTap: () => onJumpToPage(
                        group.entries[i].observation.pageNumber,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DailyEntryRow extends StatelessWidget {
  final SessionObservationEntry entry;
  final VoidCallback onTap;

  const _DailyEntryRow({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final obs = entry.observation;
    final surahName = getSurahNameArabic(obs.start.surah);
    final verseLabel = convertToArabicNumber('${obs.start.verse}');
    final snippet = extractObservationQcfSnippet(obs);
    final note = obs.note?.trim();

    return InkWell(
      borderRadius: BorderRadius.circular(14),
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
                    vertical: 2,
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
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_left_rounded,
                  size: 18,
                  color: palette.mutedInk,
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
    );
  }
}
