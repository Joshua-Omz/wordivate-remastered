// Purpose: Data Access Object for local SQLite caching and offline querying of vocabulary entries.
// Architecture: client/lib/core/database/dao/vocab_entry_dao.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../features/library/domain/library_filter.dart';
import '../../../features/library/domain/vocab_entry.dart';
import '../app_database.dart';
import '../tables.dart';

/// SQLite Data Access Object managing offline caching of vocabulary items.
class VocabEntryDao {
  final AppDatabase _appDatabase;
  final Database? _testDb;

  VocabEntryDao(this._appDatabase, [this._testDb]);

  Future<Database> _getDb() async {
    if (_testDb != null) return _testDb;
    return await _appDatabase.database;
  }

  /// Atomically upserts a batch of vocabulary entries into local SQLite.
  /// Uses SQLite ConflictAlgorithm.replace to overwrite stale data with fresh server state.
  Future<void> upsertEntries(List<VocabEntry> entries) async {
    if (entries.isEmpty) return;

    final db = await _getDb();
    final batch = db.batch();

    for (final entry in entries) {
      batch.insert(
        Tables.cachedVocabEntries,
        entry.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    await batch.commit(noResult: true);
  }

  /// Upserts a single vocabulary entry into the local cache.
  Future<void> upsertEntry(VocabEntry entry) async {
    final db = await _getDb();
    await db.insert(
      Tables.cachedVocabEntries,
      entry.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Parameterized search and filtering across locally cached entries.
  /// Strictly scopes queries by authenticated [userId] to ensure privacy.
  Future<List<VocabEntry>> queryEntries({
    required String userId,
    String? query,
    String? partOfSpeech,
    UnderstandingFlag? understandingFlag,
    LibrarySortOrder sortOrder = LibrarySortOrder.dateDesc,
    int limit = 50,
    int offset = 0,
  }) async {
    final db = await _getDb();

    final whereClauses = <String>['user_id = ?'];
    final whereArgs = <dynamic>[userId];

    if (query != null && query.trim().isNotEmpty) {
      final sanitized = '%${query.trim()}%';
      whereClauses.add(
        '(headword LIKE ? OR personal_definition LIKE ? OR official_definition LIKE ?)',
      );
      whereArgs.addAll([sanitized, sanitized, sanitized]);
    }

    if (partOfSpeech != null && partOfSpeech.trim().isNotEmpty) {
      whereClauses.add('part_of_speech = ?');
      whereArgs.add(partOfSpeech.trim().toLowerCase());
    }

    if (understandingFlag != null) {
      whereClauses.add('understanding_flag = ?');
      whereArgs.add(understandingFlag.value);
    }

    String orderByClause;
    switch (sortOrder) {
      case LibrarySortOrder.dateAsc:
        orderByClause = 'created_at ASC';
        break;
      case LibrarySortOrder.headwordAsc:
        orderByClause = 'headword ASC';
        break;
      case LibrarySortOrder.dateDesc:
        orderByClause = 'created_at DESC';
        break;
    }

    final List<Map<String, dynamic>> rows = await db.query(
      Tables.cachedVocabEntries,
      where: whereClauses.join(' AND '),
      whereArgs: whereArgs,
      orderBy: orderByClause,
      limit: limit,
      offset: offset,
    );

    return rows.map((map) => VocabEntry.fromMap(map)).toList();
  }

  /// Retrieves a single vocabulary entry by primary ID.
  Future<VocabEntry?> getEntryById(String id) async {
    final db = await _getDb();
    final List<Map<String, dynamic>> rows = await db.query(
      Tables.cachedVocabEntries,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (rows.isEmpty) return null;
    return VocabEntry.fromMap(rows.first);
  }

  /// Deletes a vocabulary entry from the local SQLite cache.
  Future<int> deleteEntry(String id) async {
    final db = await _getDb();
    return await db.delete(
      Tables.cachedVocabEntries,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Clears all cached vocabulary entries for a specific user upon logout.
  Future<int> clearUserEntries(String userId) async {
    final db = await _getDb();
    return await db.delete(
      Tables.cachedVocabEntries,
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }
}

/// Riverpod provider exposing the VocabEntryDao instance.
final vocabEntryDaoProvider = Provider<VocabEntryDao>((ref) {
  final appDb = ref.watch(appDatabaseProvider);
  return VocabEntryDao(appDb);
});
