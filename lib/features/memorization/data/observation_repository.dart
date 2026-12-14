import '../../../core/database/app_database.dart';
import '../models/memorization_observation.dart';

/// Data access layer for [MemorizationObservation] records backed by [AppDatabase].
class ObservationRepository {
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
    await db.update(
      AppDatabase.tableObservations,
      {'category': type.key, 'note': note},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteObservation(int id) async {
    final db = await _dbProvider().database;
    await db.delete(
      AppDatabase.tableObservations,
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
