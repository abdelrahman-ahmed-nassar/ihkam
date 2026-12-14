import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';

/// A page bookmark saved by the user to mark a reading position in the Mushaf.
@immutable
class PageBookmark {
  final int pageNumber;
  final String? label;
  final DateTime createdAt;

  const PageBookmark({
    required this.pageNumber,
    this.label,
    required this.createdAt,
  });

  factory PageBookmark.fromMap(Map<String, Object?> map) {
    return PageBookmark(
      pageNumber: map['page_number'] as int,
      label: map['label'] as String?,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}

/// SQLite-backed repository for Mushaf page bookmarks.
class BookmarkRepository {
  final AppDatabase? _customDb;

  const BookmarkRepository._([this._customDb]);

  static const BookmarkRepository instance = BookmarkRepository._();

  factory BookmarkRepository.withDatabase(AppDatabase db) =>
      BookmarkRepository._(db);

  AppDatabase get _db => _customDb ?? AppDatabase.instance;

  Future<List<PageBookmark>> getAll() async {
    final db = await _db.database;
    final rows = await db.query(
      AppDatabase.tableBookmarks,
      orderBy: 'created_at DESC',
    );
    return rows.map(PageBookmark.fromMap).toList();
  }

  Future<Set<int>> getAllPageNumbers() async {
    final db = await _db.database;
    final rows = await db.query(
      AppDatabase.tableBookmarks,
      columns: ['page_number'],
    );
    return rows.map((row) => row['page_number'] as int).toSet();
  }

  Future<bool> isBookmarked(int pageNumber) async {
    final db = await _db.database;
    final rows = await db.query(
      AppDatabase.tableBookmarks,
      columns: ['page_number'],
      where: 'page_number = ?',
      whereArgs: [pageNumber],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  /// Adds a bookmark for [pageNumber] (or updates its label if it already exists).
  Future<PageBookmark> save({
    required int pageNumber,
    String? label,
  }) async {
    final db = await _db.database;
    final trimmed = label?.trim();
    final normalizedLabel = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    final now = DateTime.now().toUtc();
    await db.insert(
      AppDatabase.tableBookmarks,
      {
        'page_number': pageNumber,
        'label': normalizedLabel,
        'created_at': now.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return PageBookmark(
      pageNumber: pageNumber,
      label: normalizedLabel,
      createdAt: now,
    );
  }

  /// Toggles bookmark state for [pageNumber]. Returns `true` if now bookmarked,
  /// `false` if removed.
  Future<bool> toggle(int pageNumber) async {
    if (await isBookmarked(pageNumber)) {
      await delete(pageNumber);
      return false;
    }
    await save(pageNumber: pageNumber);
    return true;
  }

  Future<void> delete(int pageNumber) async {
    final db = await _db.database;
    await db.delete(
      AppDatabase.tableBookmarks,
      where: 'page_number = ?',
      whereArgs: [pageNumber],
    );
  }
}
