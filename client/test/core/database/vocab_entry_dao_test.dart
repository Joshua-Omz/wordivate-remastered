// Purpose: Unit test suite for VocabEntryDao SQLite operations, filtering, and user scoping.
// Architecture: client/test/core/database/vocab_entry_dao_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:wordivate/core/database/app_database.dart';
import 'package:wordivate/core/database/dao/vocab_entry_dao.dart';
import 'package:wordivate/features/library/domain/library_filter.dart';
import 'package:wordivate/features/library/domain/vocab_entry.dart';

/// Fake in-memory mock for Database batch execution.
class FakeBatch implements Batch {
  final List<Map<String, dynamic>> storage;
  final List<Map<String, dynamic>> insertedRows = [];

  FakeBatch(this.storage);

  @override
  void insert(String table, Map<String, Object?> values,
      {String? nullColumnHack, ConflictAlgorithm? conflictAlgorithm}) {
    final row = Map<String, dynamic>.from(values);
    insertedRows.add(row);
    storage.removeWhere((item) => item['id'] == row['id']);
    storage.add(row);
  }

  @override
  Future<List<Object?>> commit({
    bool? exclusive,
    bool? noResult,
    bool? continueOnError,
  }) async {
    return [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Fake in-memory mock for Database queries and commands.
class FakeDatabase implements Database {
  final List<Map<String, dynamic>> storage = [];
  late final FakeBatch batchInstance;

  FakeDatabase() {
    batchInstance = FakeBatch(storage);
  }

  String? lastQueryWhere;
  List<Object?>? lastQueryArgs;
  String? lastOrderBy;
  int? lastLimit;
  int? lastOffset;

  String? lastDeleteWhere;
  List<Object?>? lastDeleteArgs;

  @override
  Batch batch() => batchInstance;

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    storage.removeWhere((item) => item['id'] == values['id']);
    storage.add(Map<String, dynamic>.from(values));
    return 1;
  }

  @override
  Future<List<Map<String, Object?>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) async {
    lastQueryWhere = where;
    lastQueryArgs = whereArgs;
    lastOrderBy = orderBy;
    lastLimit = limit;
    lastOffset = offset;

    // Filter memory storage based on where clause simulation
    return storage.where((row) {
      if (where == 'id = ?' && whereArgs != null && whereArgs.isNotEmpty) {
        return row['id'] == whereArgs[0];
      }
      if (whereArgs != null && whereArgs.isNotEmpty) {
        final userId = whereArgs[0];
        if (row['user_id'] != userId) return false;
      }
      return true;
    }).toList();
  }

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    lastDeleteWhere = where;
    lastDeleteArgs = whereArgs;
    return 1;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('VocabEntryDao Unit Test Suite', () {
    late FakeDatabase fakeDb;
    late VocabEntryDao dao;

    final testEntry1 = VocabEntry(
      id: 'entry-1',
      userId: 'user-100',
      headword: 'ephemeral',
      partOfSpeech: 'adjective',
      phonetic: '/ɪˈfɛm.ər.əl/',
      officialDefinition: 'Lasting for a very short time.',
      personalDefinition: 'Like a morning fog that disappears quickly.',
      definitionOrigin: PersonalDefOrigin.userWritten,
      understandingFlag: UnderstandingFlag.ok,
      intervalDays: 3,
      createdAt: DateTime.parse('2026-10-20T10:00:00Z'),
      updatedAt: DateTime.parse('2026-10-20T10:00:00Z'),
    );

    final testEntry2 = VocabEntry(
      id: 'entry-2',
      userId: 'user-100',
      headword: 'mitigate',
      partOfSpeech: 'verb',
      phonetic: '/ˈmɪt.ɪ.ɡeɪt/',
      officialDefinition: 'To make something less severe or painful.',
      personalDefinition: 'Wearing a helmet to soften impact.',
      definitionOrigin: PersonalDefOrigin.userApprovedAiEdit,
      understandingFlag: UnderstandingFlag.needsReview,
      discrepancyNote: 'Ensure nuance distinguishes prevention vs lessening.',
      intervalDays: 1,
      createdAt: DateTime.parse('2026-10-21T11:00:00Z'),
      updatedAt: DateTime.parse('2026-10-21T11:00:00Z'),
    );

    setUp(() {
      fakeDb = FakeDatabase();
      dao = VocabEntryDao(AppDatabase.instance, fakeDb);
    });

    test('upsertEntry inserts row with ConflictAlgorithm.replace', () async {
      await dao.upsertEntry(testEntry1);

      expect(fakeDb.storage.length, 1);
      expect(fakeDb.storage.first['id'], 'entry-1');
      expect(fakeDb.storage.first['headword'], 'ephemeral');
      expect(fakeDb.storage.first['understanding_flag'], 'ok');
    });

    test('upsertEntries delegates batch execution', () async {
      await dao.upsertEntries([testEntry1, testEntry2]);

      expect(fakeDb.batchInstance.insertedRows.length, 2);
      expect(fakeDb.batchInstance.insertedRows[0]['headword'], 'ephemeral');
      expect(fakeDb.batchInstance.insertedRows[1]['headword'], 'mitigate');
    });

    test('queryEntries constructs parameterized SQL with user scoping and filters',
        () async {
      fakeDb.storage.addAll([testEntry1.toMap(), testEntry2.toMap()]);

      final results = await dao.queryEntries(
        userId: 'user-100',
        query: 'fog',
        partOfSpeech: 'adjective',
        understandingFlag: UnderstandingFlag.ok,
        sortOrder: LibrarySortOrder.headwordAsc,
        limit: 25,
        offset: 5,
      );

      expect(fakeDb.lastQueryWhere, contains('user_id = ?'));
      expect(fakeDb.lastQueryWhere,
          contains('(headword LIKE ? OR personal_definition LIKE ? OR official_definition LIKE ?)'));
      expect(fakeDb.lastQueryWhere, contains('part_of_speech = ?'));
      expect(fakeDb.lastQueryWhere, contains('understanding_flag = ?'));

      expect(fakeDb.lastQueryArgs, contains('user-100'));
      expect(fakeDb.lastQueryArgs, contains('%fog%'));
      expect(fakeDb.lastQueryArgs, contains('adjective'));
      expect(fakeDb.lastQueryArgs, contains('ok'));

      expect(fakeDb.lastOrderBy, 'headword ASC');
      expect(fakeDb.lastLimit, 25);
      expect(fakeDb.lastOffset, 5);
      expect(results.isNotEmpty, isTrue);
    });

    test('getEntryById queries single entry with limit 1', () async {
      fakeDb.storage.add(testEntry1.toMap());

      final entry = await dao.getEntryById('entry-1');

      expect(fakeDb.lastQueryWhere, 'id = ?');
      expect(fakeDb.lastQueryArgs, ['entry-1']);
      expect(entry, isNotNull);
      expect(entry!.headword, 'ephemeral');
    });

    test('deleteEntry deletes row by id', () async {
      await dao.deleteEntry('entry-1');

      expect(fakeDb.lastDeleteWhere, 'id = ?');
      expect(fakeDb.lastDeleteArgs, ['entry-1']);
    });

    test('clearUserEntries deletes rows scoped to user_id', () async {
      await dao.clearUserEntries('user-100');

      expect(fakeDb.lastDeleteWhere, 'user_id = ?');
      expect(fakeDb.lastDeleteArgs, ['user-100']);
    });
  });
}
