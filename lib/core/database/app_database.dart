import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../quran/quran_metadata.dart';

/// Central SQLite connection manager and schema lifecycle for the app.
class AppDatabase {
  static const dbName = 'ihkam.db';
  static const dbVersion = 9;
  static const tableObservations = 'observations';
  static const tableMutashabihatGroups = 'mutashabihat_groups';
  static const tableMutashabihatGroupItems = 'mutashabihat_group_items';
  static const tableTadabbur = 'tadabbur_notes';
  static const tableBookmarks = 'bookmarks';

  static AppDatabase instance = AppDatabase._();

  Database? _db;
  Future<Database>? _openingFuture;
  final String? _customPath;

  AppDatabase._([this._customPath]);

  /// Creates an isolated database instance (e.g. [inMemoryDatabasePath] in tests).
  factory AppDatabase.withPath(String path) => AppDatabase._(path);

  Future<Database> get database {
    final existing = _db;
    if (existing != null && existing.isOpen) return Future.value(existing);
    return _openingFuture ??= _open();
  }

  Future<Database> _open() async {
    try {
      final dbPath = _customPath ?? p.join(await getDatabasesPath(), dbName);
      final opened = await openDatabase(
        dbPath,
        version: dbVersion,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE $tableObservations (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              session_id INTEGER,
              page_number INTEGER NOT NULL,
              start_surah INTEGER NOT NULL,
              start_verse INTEGER NOT NULL,
              start_word INTEGER NOT NULL,
              end_surah INTEGER NOT NULL,
              end_verse INTEGER NOT NULL,
              end_word INTEGER NOT NULL,
              start_global_ayah INTEGER NOT NULL,
              end_global_ayah INTEGER NOT NULL,
              category TEXT NOT NULL,
              note TEXT,
              mutashabihat_group_id INTEGER,
              created_at TEXT NOT NULL
            )
          ''');
          await db.execute(
            'CREATE INDEX idx_observations_page ON $tableObservations(page_number)',
          );
          await db.execute(
            'CREATE INDEX idx_observations_session ON $tableObservations(session_id)',
          );
          await db.execute(
            'CREATE INDEX idx_observations_global_ayah '
            'ON $tableObservations(start_global_ayah, end_global_ayah)',
          );
          await db.execute(
            'CREATE INDEX idx_observations_surah '
            'ON $tableObservations(start_surah)',
          );
          await db.execute(
            'CREATE INDEX idx_observations_mutashabihat_group '
            'ON $tableObservations(mutashabihat_group_id)',
          );
          await _createMutashabihatGroupTables(db);
          await _createTadabburTable(db);
          await _createBookmarksTable(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await db.execute(
              'CREATE INDEX IF NOT EXISTS idx_highlights_session '
              'ON highlights(session_id)',
            );
          }
          if (oldVersion < 3) {
            await db.execute(
              'ALTER TABLE highlights RENAME TO $tableObservations',
            );
            await db.execute('DROP INDEX IF EXISTS idx_highlights_page');
            await db.execute('DROP INDEX IF EXISTS idx_highlights_session');
            await db.execute(
              'CREATE INDEX IF NOT EXISTS idx_observations_page '
              'ON $tableObservations(page_number)',
            );
            await db.execute(
              'CREATE INDEX IF NOT EXISTS idx_observations_session '
              'ON $tableObservations(session_id)',
            );
          }
          if (oldVersion < 4) {
            await db.execute(
              'ALTER TABLE $tableObservations '
              'ADD COLUMN start_global_ayah INTEGER NOT NULL DEFAULT 1',
            );
            await db.execute(
              'ALTER TABLE $tableObservations '
              'ADD COLUMN end_global_ayah INTEGER NOT NULL DEFAULT 1',
            );
            final rows = await db.query(
              tableObservations,
              columns: [
                'id',
                'start_surah',
                'start_verse',
                'end_surah',
                'end_verse',
              ],
            );
            for (final row in rows) {
              final startG = globalAyahId(
                row['start_surah'] as int,
                row['start_verse'] as int,
              );
              final endG = globalAyahId(
                row['end_surah'] as int,
                row['end_verse'] as int,
              );
              await db.update(
                tableObservations,
                {'start_global_ayah': startG, 'end_global_ayah': endG},
                where: 'id = ?',
                whereArgs: [row['id']],
              );
            }
            await db.execute(
              'CREATE INDEX IF NOT EXISTS idx_observations_global_ayah '
              'ON $tableObservations(start_global_ayah, end_global_ayah)',
            );
          }
          if (oldVersion < 5) {
            await db.execute(
              'CREATE INDEX IF NOT EXISTS idx_observations_surah '
              'ON $tableObservations(start_surah)',
            );
          }
          if (oldVersion < 6) {
            await _createTadabburTable(db);
          }
          if (oldVersion < 7) {
            await _createBookmarksTable(db);
          }
          if (oldVersion < 8) {
            await db.execute(
              'ALTER TABLE $tableObservations '
              'ADD COLUMN mutashabihat_group_id INTEGER',
            );
            await db.execute(
              'CREATE INDEX IF NOT EXISTS idx_observations_mutashabihat_group '
              'ON $tableObservations(mutashabihat_group_id)',
            );
          }
          if (oldVersion < 9) {
            await _createMutashabihatGroupTables(db);
            // Migrate any existing v8 mutashabihat_group_id groups.
            final legacyRows = await db.query(
              tableObservations,
              columns: [
                'id',
                'start_surah',
                'start_verse',
                'mutashabihat_group_id',
                'created_at',
              ],
              where: 'mutashabihat_group_id IS NOT NULL',
              orderBy: 'start_global_ayah ASC, id ASC',
            );
            final byLegacyId = <int, List<Map<String, Object?>>>{};
            for (final row in legacyRows) {
              final gId = row['mutashabihat_group_id'] as int?;
              if (gId != null) (byLegacyId[gId] ??= []).add(row);
            }
            for (final entry in byLegacyId.entries) {
              final first = entry.value.first;
              final newGroupId = await db.insert(tableMutashabihatGroups, {
                'name': 'متشابهة ${first['start_surah']}:${first['start_verse']}',
                'created_at': first['created_at'] as String,
              });
              for (final row in entry.value) {
                await db.insert(
                  tableMutashabihatGroupItems,
                  {
                    'group_id': newGroupId,
                    'observation_id': row['id'] as int,
                  },
                  conflictAlgorithm: ConflictAlgorithm.ignore,
                );
              }
            }
          }
        },
      );
      _db = opened;
      return opened;
    } finally {
      _openingFuture = null;
    }
  }

  Future<void> _createMutashabihatGroupTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableMutashabihatGroups (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableMutashabihatGroupItems (
        group_id INTEGER NOT NULL,
        observation_id INTEGER NOT NULL,
        PRIMARY KEY (group_id, observation_id)
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_mutashabihat_group_items_obs '
      'ON $tableMutashabihatGroupItems(observation_id)',
    );
  }

  Future<void> _createTadabburTable(Database db) {
    return db.execute('''
      CREATE TABLE IF NOT EXISTS $tableTadabbur (
        global_ayah INTEGER PRIMARY KEY,
        surah INTEGER NOT NULL,
        verse INTEGER NOT NULL,
        note TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createBookmarksTable(Database db) {
    return db.execute('''
      CREATE TABLE IF NOT EXISTS $tableBookmarks (
        page_number INTEGER PRIMARY KEY,
        label TEXT,
        created_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> close() async {
    _openingFuture = null;
    await _db?.close();
    _db = null;
  }
}
