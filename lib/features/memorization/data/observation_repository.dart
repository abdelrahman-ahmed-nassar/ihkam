import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../../core/quran/quran_metadata.dart';
import '../models/memorization_observation.dart';

/// A user-created Mutashabihat group with a name and 1+ linked observations.
@immutable
class PersonalMutashabihatGroup {
  final int id;
  final String name;
  final DateTime createdAt;
  final List<MemorizationObservation> observations;

  const PersonalMutashabihatGroup({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.observations,
  });
}

/// Data access layer for [MemorizationObservation] records backed by [AppDatabase].
class ObservationRepository {
  /// Increments whenever Mutashabihat groups or memberships change, allowing
  /// open Mutashabihat views to refresh automatically.
  static final ValueNotifier<int> mutashabihatLinksVersion =
      ValueNotifier<int>(0);

  final AppDatabase Function() _dbProvider;

  const ObservationRepository([AppDatabase Function()? dbProvider])
      : _dbProvider = dbProvider ?? _defaultDb;

  static AppDatabase _defaultDb() => AppDatabase.instance;

  static const ObservationRepository instance = ObservationRepository();

  Future<List<MemorizationObservation>> getObservationsForPage(
    int pageNumber,
  ) async {
    final db = await _dbProvider().database;
    final rows = await db.query(
      AppDatabase.tableObservations,
      where: 'page_number = ?',
      whereArgs: [pageNumber],
      orderBy: 'id ASC',
    );
    return rows.map(MemorizationObservation.fromMap).toList();
  }

  Future<List<MemorizationObservation>> getAllObservations() async {
    final db = await _dbProvider().database;
    final rows = await db.query(
      AppDatabase.tableObservations,
      orderBy: 'created_at DESC, id DESC',
    );
    return rows.map(MemorizationObservation.fromMap).toList();
  }

  Future<List<MemorizationObservation>> getMutashabihatObservations() async {
    final db = await _dbProvider().database;
    final rows = await db.query(
      AppDatabase.tableObservations,
      where: 'category = ?',
      whereArgs: [ObservationType.mutashabihat.key],
      orderBy: 'start_global_ayah ASC, start_word ASC, id ASC',
    );
    return rows.map(MemorizationObservation.fromMap).toList();
  }

  /// Returns `متشابهات` observations that do not belong to any group yet.
  Future<List<MemorizationObservation>>
      getUngroupedMutashabihatObservations() async {
    final db = await _dbProvider().database;
    final rows = await db.rawQuery('''
      SELECT o.*
      FROM ${AppDatabase.tableObservations} o
      LEFT JOIN ${AppDatabase.tableMutashabihatGroupItems} gi
        ON gi.observation_id = o.id
      WHERE o.category = ? AND gi.observation_id IS NULL
      ORDER BY o.start_global_ayah ASC, o.start_word ASC, o.id ASC
    ''', [ObservationType.mutashabihat.key]);
    return rows.map(MemorizationObservation.fromMap).toList();
  }

  /// Returns all user-created Mutashabihat groups with their member
  /// observations sorted in Mushaf order.
  Future<List<PersonalMutashabihatGroup>> getAllMutashabihatGroups() async {
    final db = await _dbProvider().database;
    final groupRows = await db.query(
      AppDatabase.tableMutashabihatGroups,
      orderBy: 'id DESC',
    );
    if (groupRows.isEmpty) return const [];

    final joinRows = await db.rawQuery('''
      SELECT gi.group_id, o.*
      FROM ${AppDatabase.tableMutashabihatGroupItems} gi
      INNER JOIN ${AppDatabase.tableObservations} o ON o.id = gi.observation_id
      ORDER BY o.start_global_ayah ASC, o.start_word ASC, o.id ASC
    ''');

    final membersByGroup = <int, List<MemorizationObservation>>{};
    for (final row in joinRows) {
      final gId = row['group_id'] as int;
      (membersByGroup[gId] ??= []).add(MemorizationObservation.fromMap(row));
    }

    return [
      for (final g in groupRows)
        PersonalMutashabihatGroup(
          id: g['id'] as int,
          name: g['name'] as String,
          createdAt: DateTime.parse(g['created_at'] as String),
          observations: membersByGroup[g['id'] as int] ?? const [],
        ),
    ];
  }

  /// Returns the IDs of all Mutashabihat groups that [obsId] belongs to.
  Future<Set<int>> getGroupIdsForObservation(int obsId) async {
    final db = await _dbProvider().database;
    final rows = await db.query(
      AppDatabase.tableMutashabihatGroupItems,
      columns: ['group_id'],
      where: 'observation_id = ?',
      whereArgs: [obsId],
    );
    return {for (final r in rows) r['group_id'] as int};
  }

  /// Returns all Mutashabihat groups that contain at least one observation
  /// overlapping `(surah, verse)`.
  Future<List<PersonalMutashabihatGroup>> getMutashabihatGroupsForAyah(
    int surah,
    int verse,
  ) async {
    final allGroups = await getAllMutashabihatGroups();
    if (allGroups.isEmpty) return const [];
    final ayahId = globalAyahId(surah, verse);
    return allGroups
        .where(
          (g) => g.observations.any(
            (o) => o.startGlobalAyah <= ayahId && o.endGlobalAyah >= ayahId,
          ),
        )
        .toList();
  }

  Future<PersonalMutashabihatGroup> createMutashabihatGroup({
    required String name,
    int? initialObservationId,
  }) async {
    final db = await _dbProvider().database;
    final now = DateTime.now();
    final trimmed = name.trim();
    final groupName = trimmed.isEmpty ? 'متشابهة' : trimmed;
    final groupId = await db.transaction((txn) async {
      final id = await txn.insert(AppDatabase.tableMutashabihatGroups, {
        'name': groupName,
        'created_at': now.toIso8601String(),
      });
      if (initialObservationId != null) {
        await txn.insert(
          AppDatabase.tableMutashabihatGroupItems,
          {'group_id': id, 'observation_id': initialObservationId},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      return id;
    });
    mutashabihatLinksVersion.value++;
    final groups = await getAllMutashabihatGroups();
    return groups.firstWhere(
      (g) => g.id == groupId,
      orElse: () => PersonalMutashabihatGroup(
        id: groupId,
        name: groupName,
        createdAt: now,
        observations: const [],
      ),
    );
  }

  Future<void> renameMutashabihatGroup(int groupId, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    final db = await _dbProvider().database;
    await db.update(
      AppDatabase.tableMutashabihatGroups,
      {'name': trimmed},
      where: 'id = ?',
      whereArgs: [groupId],
    );
    mutashabihatLinksVersion.value++;
  }

  Future<void> deleteMutashabihatGroup(int groupId) async {
    final db = await _dbProvider().database;
    await db.transaction((txn) async {
      await txn.delete(
        AppDatabase.tableMutashabihatGroupItems,
        where: 'group_id = ?',
        whereArgs: [groupId],
      );
      await txn.delete(
        AppDatabase.tableMutashabihatGroups,
        where: 'id = ?',
        whereArgs: [groupId],
      );
    });
    mutashabihatLinksVersion.value++;
  }

  Future<void> addObservationToGroup(int groupId, int obsId) async {
    final db = await _dbProvider().database;
    await db.insert(
      AppDatabase.tableMutashabihatGroupItems,
      {'group_id': groupId, 'observation_id': obsId},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    mutashabihatLinksVersion.value++;
  }

  Future<void> removeObservationFromGroup(int groupId, int obsId) async {
    final db = await _dbProvider().database;
    await db.transaction((txn) async {
      await txn.delete(
        AppDatabase.tableMutashabihatGroupItems,
        where: 'group_id = ? AND observation_id = ?',
        whereArgs: [groupId, obsId],
      );
      await _deleteGroupIfEmpty(txn, groupId);
    });
    mutashabihatLinksVersion.value++;
  }

  Future<MemorizationObservation> insertObservation(
    MemorizationObservation observation,
  ) async {
    final db = await _dbProvider().database;
    final id = await db.insert(
      AppDatabase.tableObservations,
      observation.toMap(),
    );
    return observation.copyWith(id: id);
  }

  Future<void> updateObservation(
    int id, {
    required ObservationType type,
    String? note,
  }) async {
    final db = await _dbProvider().database;
    await db.transaction((txn) async {
      await txn.update(
        AppDatabase.tableObservations,
        {'category': type.key, 'note': note},
        where: 'id = ?',
        whereArgs: [id],
      );
      if (type != ObservationType.mutashabihat) {
        await _removeObservationFromAllGroups(txn, id);
      }
    });
    mutashabihatLinksVersion.value++;
  }

  Future<void> deleteObservation(int id) async {
    final db = await _dbProvider().database;
    await db.transaction((txn) async {
      await _removeObservationFromAllGroups(txn, id);
      await txn.delete(
        AppDatabase.tableSessionEvents,
        where: 'observation_id = ?',
        whereArgs: [id],
      );
      await txn.delete(
        AppDatabase.tableObservations,
        where: 'id = ?',
        whereArgs: [id],
      );
    });
    mutashabihatLinksVersion.value++;
  }

  /// Increments [repeat_count] by 1 and reactivates the observation if mastered.
  Future<int> incrementRepeatCount(int id) async {
    final db = await _dbProvider().database;
    await db.rawUpdate(
      '''
      UPDATE ${AppDatabase.tableObservations}
      SET repeat_count = repeat_count + 1,
          is_mastered = 0
      WHERE id = ?
      ''',
      [id],
    );
    final rows = await db.query(
      AppDatabase.tableObservations,
      columns: ['repeat_count'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return 1;
    return (rows.first['repeat_count'] as int?) ?? 1;
  }

  /// Marks an observation as mastered (`true`) or active (`false`).
  Future<void> setMastered(int id, bool isMastered) async {
    final db = await _dbProvider().database;
    await db.update(
      AppDatabase.tableObservations,
      {'is_mastered': isMastered ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<void> _removeObservationFromAllGroups(
    Transaction txn,
    int obsId,
  ) async {
    final affected = await txn.query(
      AppDatabase.tableMutashabihatGroupItems,
      columns: ['group_id'],
      where: 'observation_id = ?',
      whereArgs: [obsId],
    );
    if (affected.isEmpty) return;
    await txn.delete(
      AppDatabase.tableMutashabihatGroupItems,
      where: 'observation_id = ?',
      whereArgs: [obsId],
    );
    for (final row in affected) {
      await _deleteGroupIfEmpty(txn, row['group_id'] as int);
    }
  }

  static Future<void> _deleteGroupIfEmpty(Transaction txn, int groupId) async {
    final remaining = await txn.query(
      AppDatabase.tableMutashabihatGroupItems,
      columns: ['observation_id'],
      where: 'group_id = ?',
      whereArgs: [groupId],
      limit: 1,
    );
    if (remaining.isEmpty) {
      await txn.delete(
        AppDatabase.tableMutashabihatGroups,
        where: 'id = ?',
        whereArgs: [groupId],
      );
    }
  }
}
