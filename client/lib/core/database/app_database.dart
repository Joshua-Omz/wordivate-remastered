import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'tables.dart';

/// Local SQLite database service providing offline storage and query capabilities.
class AppDatabase {
  static final AppDatabase instance = AppDatabase._internal();
  AppDatabase._internal();

  static const String _dbName = 'wordivate_local.db';
  static const int _dbVersion = 1;

  Database? _db;

  /// Retrieves or initializes the SQLite database instance.
  Future<Database> get database async {
    if (_db != null && _db!.isOpen) {
      return _db!;
    }
    _db = await _initDatabase();
    return _db!;
  }

  Future<Database> _initDatabase() async {
    final String databasesPath = await getDatabasesPath();
    final String path = p.join(databasesPath, _dbName);

    return await openDatabase(
      path,
      version: _dbVersion,
      onCreate: (Database db, int version) async {
        final Batch batch = db.batch();

        batch.execute(Tables.createCachedVocabEntriesTable);
        batch.execute(Tables.createCachedDueWordsTable);
        batch.execute(Tables.createPendingReviewsTable);
        batch.execute(Tables.createUnsentDraftsTable);

        for (final indexSql in Tables.createIndices) {
          batch.execute(indexSql);
        }

        await batch.commit(noResult: true);
      },
    );
  }

  /// Clears user-scoped data upon logout or account change.
  Future<void> clearUserData(String userId) async {
    final db = await database;
    final Batch batch = db.batch();

    batch.delete(
      Tables.cachedVocabEntries,
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    batch.delete(
      Tables.cachedDueWords,
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    batch.delete(Tables.pendingReviews);
    batch.delete(Tables.unsentDrafts);

    await batch.commit(noResult: true);
  }

  /// Closes the database connection.
  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
      _db = null;
    }
  }
}

/// Riverpod provider exposing the AppDatabase instance.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  return AppDatabase.instance;
});
