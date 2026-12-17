import 'package:flutter/foundation.dart';

import 'memorization_observation.dart';

/// Action recorded in `session_events` for an observation.
enum SessionEventAction {
  created('created', 'موضع جديد'),
  repeated('repeated', 'تكرار'),
  mastered('mastered', 'إتقان');

  final String key;
  final String labelAr;

  const SessionEventAction(this.key, this.labelAr);

  static SessionEventAction fromKey(String key) {
    return SessionEventAction.values.firstWhere(
      (a) => a.key == key,
      orElse: () => SessionEventAction.created,
    );
  }
}

/// How a review session is conducted on the Mushaf.
enum SessionMode {
  partner('partner', 'تسميع للغير'),
  selfTest('self_test', 'تسميع ذاتي');

  final String key;
  final String labelAr;

  const SessionMode(this.key, this.labelAr);

  static SessionMode fromKey(String? key) {
    return SessionMode.values.firstWhere(
      (m) => m.key == key,
      orElse: () => SessionMode.partner,
    );
  }
}

/// A user-started memorization or review sitting.
@immutable
class ReviewSession {
  final int id;
  final String name;
  final SessionMode mode;
  final int? startSurah;
  final int? endSurah;
  final DateTime startedAt;
  final DateTime? endedAt;

  const ReviewSession({
    required this.id,
    required this.name,
    this.mode = SessionMode.partner,
    this.startSurah,
    this.endSurah,
    required this.startedAt,
    this.endedAt,
  });

  bool get isActive => endedAt == null;

  ReviewSession copyWith({
    String? name,
    SessionMode? mode,
    int? startSurah,
    bool clearStartSurah = false,
    int? endSurah,
    bool clearEndSurah = false,
    DateTime? endedAt,
  }) {
    return ReviewSession(
      id: id,
      name: name ?? this.name,
      mode: mode ?? this.mode,
      startSurah: clearStartSurah ? null : (startSurah ?? this.startSurah),
      endSurah: clearEndSurah ? null : (endSurah ?? this.endSurah),
      startedAt: startedAt,
      endedAt: endedAt ?? this.endedAt,
    );
  }

  factory ReviewSession.fromMap(Map<String, Object?> map) {
    final endedRaw = map['ended_at'] as String?;
    return ReviewSession(
      id: map['id'] as int,
      name: map['name'] as String,
      mode: SessionMode.fromKey(map['mode'] as String?),
      startSurah: map['start_surah'] as int?,
      endSurah: map['end_surah'] as int?,
      startedAt: DateTime.parse(map['started_at'] as String),
      endedAt: endedRaw != null ? DateTime.parse(endedRaw) : null,
    );
  }
}

/// A single logged observation event inside a session or daily log.
@immutable
class SessionObservationEntry {
  final MemorizationObservation observation;
  final SessionEventAction action;
  final DateTime createdAt;

  const SessionObservationEntry({
    required this.observation,
    required this.action,
    required this.createdAt,
  });
}

/// Aggregated summary for a [ReviewSession] (active or completed).
@immutable
class SessionSummary {
  final ReviewSession session;
  final List<SessionObservationEntry> entries;
  final int createdCount;
  final int repeatedCount;
  final int masteredCount;
  final Map<ObservationType, int> byType;

  const SessionSummary({
    required this.session,
    required this.entries,
    required this.createdCount,
    required this.repeatedCount,
    required this.masteredCount,
    required this.byType,
  });

  int get totalEvents => entries.length;
}

/// Summary row for a session in the Sessions history list.
@immutable
class SessionListItem {
  final ReviewSession session;
  final int eventCount;
  final int uniqueObservationCount;

  const SessionListItem({
    required this.session,
    required this.eventCount,
    required this.uniqueObservationCount,
  });
}

/// Automatic daily grouping of observation events by local calendar date.
@immutable
class DailyLogGroup {
  final String dateKey;
  final DateTime date;
  final List<SessionObservationEntry> entries;
  final int createdCount;
  final int repeatedCount;
  final int masteredCount;

  const DailyLogGroup({
    required this.dateKey,
    required this.date,
    required this.entries,
    required this.createdCount,
    required this.repeatedCount,
    required this.masteredCount,
  });
}
