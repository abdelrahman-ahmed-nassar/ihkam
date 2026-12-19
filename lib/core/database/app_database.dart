import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../quran/quran_metadata.dart';

/// Central SQLite connection manager and schema lifecycle for the app.
class AppDatabase {
  static const dbName = 'ihkam.db';
  static const dbVersion = 12;
  static const tableObservations = 'observations';
  static const tableMutashabihatGroups = 'mutashabihat_groups';
  static const tableMutashabihatGroupItems = 'mutashabihat_group_items';
  static const tableTadabbur = 'tadabbur_notes';
  static const tableBookmarks = 'bookmarks';
  static const tableSessions = 'review_sessions';
  static const tableSessionEvents = 'session_events';

  static AppDatabase instance = AppDatabase._();

  Database? _db;
  Future<Database>? _openingFuture;
  final String _dbFileName;
  final String? _customPath;

  AppDatabase._({String dbFileName = dbName, String? customPath})
      : _dbFileName = dbFileName,
        _customPath = customPath;

  /// Creates an isolated database instance (e.g. [inMemoryDatabasePath] in tests).
  factory AppDatabase.withPath(String path) =>
      AppDatabase._(customPath: path);

  /// Creates a database instance backed by [fileName] in the platform DB folder.
  factory AppDatabase.forFileName(String fileName) =>
      AppDatabase._(dbFileName: fileName);

  bool get isCustomPath => _customPath != null;

  String get fileName => _dbFileName;

  static Future<void> deleteDatabaseFile(String fileName) async {
    final dbPath = p.join(await getDatabasesPath(), fileName);
    await deleteDatabase(dbPath);
  }

  Future<Database> get database {
    final existing = _db;
    if (existing != null && existing.isOpen) return Future.value(existing);
    return _openingFuture ??= _open();
  }

  Future<Database> _open() async {
    try {
      final dbPath = _customPath ?? p.join(await getDatabasesPath(), _dbFileName);
      final opened = await openDatabase(
        dbPath,
        version: dbVersion,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE $tableObservations (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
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
              repeat_count INTEGER NOT NULL DEFAULT 1,
              is_mastered INTEGER NOT NULL DEFAULT 0,
              created_at TEXT NOT NULL
            )
          ''');
          await db.execute(
            'CREATE INDEX idx_observations_page ON $tableObservations(page_number)',
          );
          await db.execute(
            'CREATE INDEX idx_observations_global_ayah '
            'ON $tableObservations(start_global_ayah, end_global_ayah)',
          );
          await db.execute(
            'CREATE INDEX idx_observations_surah '
            'ON $tableObservations(start_surah)',
          );
          await _createMutashabihatGroupTables(db);
          await _createTadabburTable(db);
          await _createBookmarksTable(db);
          await _createSessionTables(db);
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
            await _createMutashabihatGroupTables(db);
          }
          if (oldVersion < 9) {
            await _ensureObservationLifecycleColumns(db);
          }
          if (oldVersion < 10) {
            await _createSessionTables(db);
          }
          if (oldVersion < 11) {
            await _dropLegacyObservationSessionColumn(db);
          }
          if (oldVersion < 12) {
            await _ensureSessionModeColumn(db);
          }
        },
        onOpen: (db) async {
          await _ensureObservationLifecycleColumns(db);
          await _createSessionTables(db);
          await _dropLegacyObservationSessionColumn(db);
          await _ensureSessionModeColumn(db);
        },
      );
      _db = opened;
      return opened;
    } finally {
      _openingFuture = null;
    }
  }

  Future<void> _ensureObservationLifecycleColumns(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info($tableObservations)');
    final names = {for (final c in columns) c['name'] as String};
    if (!names.contains('repeat_count')) {
      await db.execute(
        'ALTER TABLE $tableObservations '
        'ADD COLUMN repeat_count INTEGER NOT NULL DEFAULT 1',
      );
    }
    if (!names.contains('is_mastered')) {
      await db.execute(
        'ALTER TABLE $tableObservations '
        'ADD COLUMN is_mastered INTEGER NOT NULL DEFAULT 0',
      );
    }
  }

  Future<void> _dropLegacyObservationSessionColumn(Database db) async {
    await db.execute('DROP INDEX IF EXISTS idx_observations_session');
    final columns = await db.rawQuery('PRAGMA table_info($tableObservations)');
    final names = {for (final c in columns) c['name'] as String};
    if (names.contains('session_id')) {
      await db.execute(
        'ALTER TABLE $tableObservations DROP COLUMN session_id',
      );
    }
  }

  Future<void> _ensureSessionModeColumn(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info($tableSessions)');
    final names = {for (final c in columns) c['name'] as String};
    if (!names.contains('mode')) {
      await db.execute(
        "ALTER TABLE $tableSessions ADD COLUMN mode TEXT NOT NULL DEFAULT 'partner'",
      );
    }
  }

  Future<void> _createSessionTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableSessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        mode TEXT NOT NULL DEFAULT 'partner',
        start_surah INTEGER,
        end_surah INTEGER,
        started_at TEXT NOT NULL,
        ended_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableSessionEvents (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id INTEGER,
        observation_id INTEGER NOT NULL,
        action TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_session_events_session '
      'ON $tableSessionEvents(session_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_session_events_obs '
      'ON $tableSessionEvents(observation_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_session_events_date '
      'ON $tableSessionEvents(created_at)',
    );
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
    final opening = _openingFuture;
    _openingFuture = null;
    if (opening != null) {
      try {
        final opened = await opening;
        await opened.close();
      } catch (_) {}
    } else {
      await _db?.close();
    }
    _db = null;
  }
}
