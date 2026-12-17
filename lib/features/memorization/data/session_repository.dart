import '../../../core/database/app_database.dart';
import '../models/memorization_observation.dart';
import '../models/review_session.dart';

/// Data access layer for [ReviewSession]s and `session_events` (used by both
/// named sessions and the automatic daily log).
class SessionRepository {
  final AppDatabase Function() _dbProvider;

  const SessionRepository([AppDatabase Function()? dbProvider])
      : _dbProvider = dbProvider ?? _defaultDb;

  static AppDatabase _defaultDb() => AppDatabase.instance;

  static const SessionRepository instance = SessionRepository();

  Future<ReviewSession?> getActiveSession() async {
    final db = await _dbProvider().database;
    final rows = await db.query(
      AppDatabase.tableSessions,
      where: 'ended_at IS NULL',
      orderBy: 'id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return ReviewSession.fromMap(rows.first);
  }

  Future<ReviewSession> startSession({
    required String name,
    SessionMode mode = SessionMode.partner,
    int? startSurah,
    int? endSurah,
  }) async {
    final db = await _dbProvider().database;
    final now = DateTime.now();
    final trimmed = name.trim();
    final finalName = trimmed.isEmpty ? 'جلسة مراجعة' : trimmed;
    final id = await db.transaction((txn) async {
      await txn.update(
        AppDatabase.tableSessions,
        {'ended_at': now.toIso8601String()},
        where: 'ended_at IS NULL',
      );
      return txn.insert(AppDatabase.tableSessions, {
        'name': finalName,
        'mode': mode.key,
        'start_surah': startSurah,
        'end_surah': endSurah ?? startSurah,
        'started_at': now.toIso8601String(),
        'ended_at': null,
      });
    });
    return ReviewSession(
      id: id,
      name: finalName,
      mode: mode,
      startSurah: startSurah,
      endSurah: endSurah ?? startSurah,
      startedAt: now,
    );
  }

  Future<void> updateSessionMode(int sessionId, SessionMode mode) async {
    final db = await _dbProvider().database;
    await db.update(
      AppDatabase.tableSessions,
      {'mode': mode.key},
      where: 'id = ?',
      whereArgs: [sessionId],
    );
  }

  Future<void> updateSession(
    int sessionId, {
    required String name,
    required SessionMode mode,
    int? startSurah,
    int? endSurah,
  }) async {
    final db = await _dbProvider().database;
    final trimmed = name.trim();
    final finalName = trimmed.isEmpty ? 'جلسة مراجعة' : trimmed;
    await db.update(
      AppDatabase.tableSessions,
      {
        'name': finalName,
        'mode': mode.key,
        'start_surah': startSurah,
        'end_surah': endSurah ?? startSurah,
      },
      where: 'id = ?',
      whereArgs: [sessionId],
    );
  }

  Future<void> endSession(int sessionId) async {
    final db = await _dbProvider().database;
    await db.update(
      AppDatabase.tableSessions,
      {'ended_at': DateTime.now().toIso8601String()},
      where: 'id = ? AND ended_at IS NULL',
      whereArgs: [sessionId],
    );
  }

  /// Reopens a previously ended [sessionId] as the active session, ending any
  /// currently active session first.
  Future<void> reopenSession(int sessionId) async {
    final db = await _dbProvider().database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      await txn.update(
        AppDatabase.tableSessions,
        {'ended_at': now},
        where: 'ended_at IS NULL AND id != ?',
        whereArgs: [sessionId],
      );
      await txn.update(
        AppDatabase.tableSessions,
        {'ended_at': null},
        where: 'id = ?',
        whereArgs: [sessionId],
      );
    });
  }

  Future<void> deleteSession(int sessionId) async {
    final db = await _dbProvider().database;
    await db.transaction((txn) async {
      // Keep the events in the daily log by detaching session_id.
      await txn.update(
        AppDatabase.tableSessionEvents,
        {'session_id': null},
        where: 'session_id = ?',
        whereArgs: [sessionId],
      );
      await txn.delete(
        AppDatabase.tableSessions,
        where: 'id = ?',
        whereArgs: [sessionId],
      );
    });
  }

  Future<void> logEvent({
    int? sessionId,
    required int observationId,
    required SessionEventAction action,
    DateTime? createdAt,
  }) async {
    final db = await _dbProvider().database;
    await db.insert(AppDatabase.tableSessionEvents, {
      'session_id': sessionId,
      'observation_id': observationId,
      'action': action.key,
      'created_at': (createdAt ?? DateTime.now()).toIso8601String(),
    });
  }

  Future<Set<int>> getObservationIdsForSession(int sessionId) async {
    final db = await _dbProvider().database;
    final rows = await db.rawQuery('''
      SELECT DISTINCT e.observation_id
      FROM ${AppDatabase.tableSessionEvents} e
      INNER JOIN ${AppDatabase.tableObservations} o ON o.id = e.observation_id
      WHERE e.session_id = ?
    ''', [sessionId]);
    return {for (final r in rows) r['observation_id'] as int};
  }

  Future<List<MemorizationObservation>> getObservationsForSession(
    int sessionId,
  ) async {
    final db = await _dbProvider().database;
    final rows = await db.rawQuery('''
      SELECT DISTINCT o.*
      FROM ${AppDatabase.tableSessionEvents} e
      INNER JOIN ${AppDatabase.tableObservations} o ON o.id = e.observation_id
      WHERE e.session_id = ?
      ORDER BY o.start_global_ayah ASC, o.start_word ASC, o.id ASC
    ''', [sessionId]);
    return rows.map(MemorizationObservation.fromMap).toList();
  }

  Future<SessionSummary> getSessionSummary(ReviewSession session) async {
    final db = await _dbProvider().database;
    final rows = await db.rawQuery('''
      SELECT e.action AS event_action, e.created_at AS event_created_at, o.*
      FROM ${AppDatabase.tableSessionEvents} e
      INNER JOIN ${AppDatabase.tableObservations} o ON o.id = e.observation_id
      WHERE e.session_id = ?
      ORDER BY e.id DESC
    ''', [session.id]);

    final entries = <SessionObservationEntry>[];
    var createdCount = 0;
    var repeatedCount = 0;
    var masteredCount = 0;
    final byType = <ObservationType, int>{};

    for (final row in rows) {
      final obs = MemorizationObservation.fromMap(row);
      final action = SessionEventAction.fromKey(row['event_action'] as String);
      final createdAt = DateTime.parse(row['event_created_at'] as String);
      entries.add(
        SessionObservationEntry(
          observation: obs,
          action: action,
          createdAt: createdAt,
        ),
      );
      switch (action) {
        case SessionEventAction.created:
          createdCount++;
        case SessionEventAction.repeated:
          repeatedCount++;
        case SessionEventAction.mastered:
          masteredCount++;
      }
      byType[obs.type] = (byType[obs.type] ?? 0) + 1;
    }

    return SessionSummary(
      session: session,
      entries: entries,
      createdCount: createdCount,
      repeatedCount: repeatedCount,
      masteredCount: masteredCount,
      byType: byType,
    );
  }

  Future<List<SessionListItem>> getAllSessions() async {
    final db = await _dbProvider().database;
    final sessionRows = await db.query(
      AppDatabase.tableSessions,
      orderBy: 'id DESC',
    );
    if (sessionRows.isEmpty) return const [];

    final countRows = await db.rawQuery('''
      SELECT e.session_id,
             COUNT(*) AS event_cnt,
             COUNT(DISTINCT e.observation_id) AS obs_cnt
      FROM ${AppDatabase.tableSessionEvents} e
      INNER JOIN ${AppDatabase.tableObservations} o ON o.id = e.observation_id
      WHERE e.session_id IS NOT NULL
      GROUP BY e.session_id
    ''');
    final countsBySession = <int, ({int events, int obs})>{
      for (final r in countRows)
        r['session_id'] as int: (
          events: (r['event_cnt'] as int?) ?? 0,
          obs: (r['obs_cnt'] as int?) ?? 0,
        ),
    };

    return [
      for (final s in sessionRows)
        () {
          final session = ReviewSession.fromMap(s);
          final c = countsBySession[session.id];
          return SessionListItem(
            session: session,
            eventCount: c?.events ?? 0,
            uniqueObservationCount: c?.obs ?? 0,
          );
        }(),
    ];
  }

  /// Groups all logged observation events (plus legacy observations without
  /// events) by local calendar date `YYYY-MM-DD`, newest first.
  Future<List<DailyLogGroup>> getDailyLog() async {
    final db = await _dbProvider().database;
    final eventRows = await db.rawQuery('''
      SELECT e.action AS event_action, e.created_at AS event_created_at, o.*
      FROM ${AppDatabase.tableSessionEvents} e
      INNER JOIN ${AppDatabase.tableObservations} o ON o.id = e.observation_id
      ORDER BY e.created_at DESC, e.id DESC
    ''');

    final legacyRows = await db.rawQuery('''
      SELECT o.*
      FROM ${AppDatabase.tableObservations} o
      WHERE NOT EXISTS (
        SELECT 1 FROM ${AppDatabase.tableSessionEvents} e
        WHERE e.observation_id = o.id
      )
      ORDER BY o.created_at DESC, o.id DESC
    ''');

    final byDate = <String, List<SessionObservationEntry>>{};

    void addEntry(SessionObservationEntry entry) {
      final local = entry.createdAt.toLocal();
      final key =
          '${local.year.toString().padLeft(4, '0')}-'
          '${local.month.toString().padLeft(2, '0')}-'
          '${local.day.toString().padLeft(2, '0')}';
      (byDate[key] ??= []).add(entry);
    }

    for (final row in eventRows) {
      addEntry(
        SessionObservationEntry(
          observation: MemorizationObservation.fromMap(row),
          action: SessionEventAction.fromKey(row['event_action'] as String),
          createdAt: DateTime.parse(row['event_created_at'] as String),
        ),
      );
    }

    for (final row in legacyRows) {
      final obs = MemorizationObservation.fromMap(row);
      addEntry(
        SessionObservationEntry(
          observation: obs,
          action: SessionEventAction.created,
          createdAt: obs.createdAt,
        ),
      );
    }

    final keys = byDate.keys.toList()..sort((a, b) => b.compareTo(a));
    return [
      for (final key in keys)
        () {
          final entries = byDate[key]!
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          var created = 0;
          var repeated = 0;
          var mastered = 0;
          for (final e in entries) {
            switch (e.action) {
              case SessionEventAction.created:
                created++;
              case SessionEventAction.repeated:
                repeated++;
              case SessionEventAction.mastered:
                mastered++;
            }
          }
          return DailyLogGroup(
            dateKey: key,
            date: DateTime.parse(key),
            entries: entries,
            createdCount: created,
            repeatedCount: repeated,
            masteredCount: mastered,
          );
        }(),
    ];
  }
}
