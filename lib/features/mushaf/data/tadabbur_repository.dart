import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../../core/quran/quran_metadata.dart';

/// A personal reflection (تدبر) note attached to a single ayah.
@immutable
class TadabburNote {
  final int globalAyah;
  final int surah;
  final int verse;
  final String note;
  final DateTime updatedAt;

  const TadabburNote({
    required this.globalAyah,
    required this.surah,
    required this.verse,
    required this.note,
    required this.updatedAt,
  });

  factory TadabburNote.fromMap(Map<String, Object?> map) {
    return TadabburNote(
      globalAyah: map['global_ayah'] as int,
      surah: map['surah'] as int,
      verse: map['verse'] as int,
      note: map['note'] as String,
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }
}

/// SQLite-backed repository for per-ayah Tadabbur reflection notes.
class TadabburRepository {
  final AppDatabase? _customDb;

  const TadabburRepository._([this._customDb]);

  static const TadabburRepository instance = TadabburRepository._();

  factory TadabburRepository.withDatabase(AppDatabase db) =>
      TadabburRepository._(db);

  AppDatabase get _db => _customDb ?? AppDatabase.instance;

  Future<List<TadabburNote>> getAll() async {
    final db = await _db.database;
    final rows = await db.query(
      AppDatabase.tableTadabbur,
      orderBy: 'updated_at DESC',
    );
    return rows.map(TadabburNote.fromMap).toList();
  }

  Future<TadabburNote?> getForAyah(int surah, int verse) async {
    final db = await _db.database;
    final ayahId = globalAyahId(surah, verse);
    final rows = await db.query(
      AppDatabase.tableTadabbur,
      where: 'global_ayah = ?',
      whereArgs: [ayahId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return TadabburNote.fromMap(rows.first);
  }

  /// Saves [note] for `(surah, verse)`. Deletes the stored note if trimmed
  /// [note] is empty.
  Future<TadabburNote?> saveForAyah({
    required int surah,
    required int verse,
    required String note,
  }) async {
    final trimmed = note.trim();
    if (trimmed.isEmpty) {
      await deleteForAyah(surah, verse);
      return null;
    }
    final db = await _db.database;
    final ayahId = globalAyahId(surah, verse);
    final now = DateTime.now();
    await db.insert(
      AppDatabase.tableTadabbur,
      {
        'global_ayah': ayahId,
        'surah': surah,
        'verse': verse,
        'note': trimmed,
        'updated_at': now.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return TadabburNote(
      globalAyah: ayahId,
      surah: surah,
      verse: verse,
      note: trimmed,
      updatedAt: now,
    );
  }

  Future<void> deleteForAyah(int surah, int verse) async {
    final db = await _db.database;
    await db.delete(
      AppDatabase.tableTadabbur,
      where: 'global_ayah = ?',
      whereArgs: [globalAyahId(surah, verse)],
    );
  }
}
