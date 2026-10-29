// Purpose: Unit test suite for LibraryNotifier state management, cache-aside sync, and filtering.
// Architecture: client/test/features/library/library_notifier_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:wordivate/core/database/app_database.dart';
import 'package:wordivate/core/database/dao/vocab_entry_dao.dart';
import 'package:wordivate/core/network/failure.dart';
import 'package:wordivate/features/library/application/library_notifier.dart';
import 'package:wordivate/features/library/data/library_repository.dart';
import 'package:wordivate/features/library/domain/entry_detail.dart';
import 'package:wordivate/features/library/domain/library_state.dart';
import 'package:wordivate/features/library/domain/vocab_entry.dart';

import '../../core/database/vocab_entry_dao_test.dart';

class MockLibraryRepository implements LibraryRepository {
  List<VocabEntry> entriesResult = [];
  Object? listEntriesError;

  EntryDetail? entryDetailResult;
  Object? entryDetailError;

  VocabEntry? updateEntryResult;
  Object? updateEntryError;

  Object? deleteEntryError;

  String? lastQuery;
  String? lastPartOfSpeech;
  UnderstandingFlag? lastFlag;
  String? lastDeletedId;

  @override
  Future<List<VocabEntry>> listEntries({
    String? query,
    String? partOfSpeech,
    UnderstandingFlag? understandingFlag,
    int limit = 50,
    int offset = 0,
  }) async {
    lastQuery = query;
    lastPartOfSpeech = partOfSpeech;
    lastFlag = understandingFlag;

    if (listEntriesError != null) throw listEntriesError!;
    return entriesResult;
  }

  @override
  Future<EntryDetail> getEntryDetail(String id) async {
    if (entryDetailError != null) throw entryDetailError!;
    return entryDetailResult!;
  }

  @override
  Future<VocabEntry> updateEntry(
    String id, {
    String? personalDefinition,
    String? exampleSentence,
    String? contextualNotes,
    UnderstandingFlag? understandingFlag,
    String? discrepancyNote,
  }) async {
    if (updateEntryError != null) throw updateEntryError!;
    return updateEntryResult!;
  }

  @override
  Future<void> deleteEntry(String id) async {
    lastDeletedId = id;
    if (deleteEntryError != null) throw deleteEntryError!;
  }
}

void main() {
  group('LibraryNotifier Unit Test Suite', () {
    late FakeDatabase fakeDb;
    late VocabEntryDao dao;
    late MockLibraryRepository mockRepo;

    final entry1 = VocabEntry(
      id: 'e-1',
      userId: 'user-42',
      headword: 'ephemeral',
      partOfSpeech: 'adjective',
      officialDefinition: 'Lasting for a very short time.',
      personalDefinition: 'Vanishing quickly like smoke.',
      definitionOrigin: PersonalDefOrigin.userWritten,
      understandingFlag: UnderstandingFlag.ok,
      intervalDays: 2,
      createdAt: DateTime.parse('2026-10-20T10:00:00Z'),
      updatedAt: DateTime.parse('2026-10-20T10:00:00Z'),
    );

    final entry2 = VocabEntry(
      id: 'e-2',
      userId: 'user-42',
      headword: 'mitigate',
      partOfSpeech: 'verb',
      officialDefinition: 'To make less severe.',
      personalDefinition: 'Cushioning a blow.',
      definitionOrigin: PersonalDefOrigin.userApprovedAiEdit,
      understandingFlag: UnderstandingFlag.needsReview,
      intervalDays: 1,
      createdAt: DateTime.parse('2026-10-21T11:00:00Z'),
      updatedAt: DateTime.parse('2026-10-21T11:00:00Z'),
    );

    setUp(() {
      fakeDb = FakeDatabase();
      dao = VocabEntryDao(AppDatabase.instance, fakeDb);
      mockRepo = MockLibraryRepository();
    });

    test('initializes with LibraryInitial if userId is empty', () {
      final notifier = LibraryNotifier(
        repository: mockRepo,
        dao: dao,
        userId: '',
      );

      expect(notifier.state, isA<LibraryInitial>());
    });

    test(
        'implements cache-aside sync: renders SQLite cache immediately, then syncs from remote',
        () async {
      // Seed local SQLite with entry1
      fakeDb.storage.add(entry1.toMap());

      // Remote server has entry1 and newly committed entry2
      mockRepo.entriesResult = [entry1, entry2];

      final notifier = LibraryNotifier(
        repository: mockRepo,
        dao: dao,
        userId: 'user-42',
      );

      // Wait for async loadLibrary to finish
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(notifier.state, isA<LibraryLoaded>());
      final loaded = notifier.state as LibraryLoaded;
      expect(loaded.isSyncing, isFalse);
      expect(loaded.entries.length, 2);
      expect(fakeDb.storage.length, 2);
    });

    test('offline resilience: retains local SQLite cache if remote network fails',
        () async {
      fakeDb.storage.add(entry1.toMap());
      mockRepo.listEntriesError =
          const NetworkFailure('Network connection unavailable.');

      final notifier = LibraryNotifier(
        repository: mockRepo,
        dao: dao,
        userId: 'user-42',
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(notifier.state, isA<LibraryLoaded>());
      final loaded = notifier.state as LibraryLoaded;
      expect(loaded.isSyncing, isFalse);
      expect(loaded.entries.length, 1);
      expect(loaded.entries.first.headword, 'ephemeral');
    });

    test('emits LibraryError if both SQLite cache is empty and remote network fails',
        () async {
      mockRepo.listEntriesError =
          const ServerFailure('Internal server error', 500);

      final notifier = LibraryNotifier(
        repository: mockRepo,
        dao: dao,
        userId: 'user-42',
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(notifier.state, isA<LibraryError>());
      final error = notifier.state as LibraryError;
      expect(error.message, contains('Internal server error'));
    });

    test('updates part of speech and understanding flag filter chips', () async {
      mockRepo.entriesResult = [entry2];

      final notifier = LibraryNotifier(
        repository: mockRepo,
        dao: dao,
        userId: 'user-42',
      );

      await Future<void>.delayed(const Duration(milliseconds: 20));

      notifier.setPartOfSpeech('verb');
      notifier.setUnderstandingFlag(UnderstandingFlag.needsReview);

      expect(notifier.filter.partOfSpeech, 'verb');
      expect(notifier.filter.understandingFlag, UnderstandingFlag.needsReview);

      notifier.clearFilters();
      expect(notifier.filter.partOfSpeech, isNull);
      expect(notifier.filter.understandingFlag, isNull);
    });

    test('removeEntryLocally removes entry from state and local SQLite', () async {
      fakeDb.storage.addAll([entry1.toMap(), entry2.toMap()]);
      mockRepo.entriesResult = [entry1, entry2];

      final notifier = LibraryNotifier(
        repository: mockRepo,
        dao: dao,
        userId: 'user-42',
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect((notifier.state as LibraryLoaded).entries.length, 2);

      await notifier.removeEntryLocally('e-1');

      final loaded = notifier.state as LibraryLoaded;
      expect(loaded.entries.length, 1);
      expect(loaded.entries.first.id, 'e-2');
      expect(fakeDb.lastDeleteWhere, 'id = ?');
      expect(fakeDb.lastDeleteArgs, ['e-1']);
    });
  });
}
