// Purpose: Unit test suite for WordDetailNotifier state management, revisions, and mutations.
// Architecture: client/test/features/library/word_detail_notifier_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:wordivate/core/database/app_database.dart';
import 'package:wordivate/core/database/dao/vocab_entry_dao.dart';
import 'package:wordivate/core/network/failure.dart';
import 'package:wordivate/features/library/application/word_detail_notifier.dart';
import 'package:wordivate/features/library/domain/entry_detail.dart';
import 'package:wordivate/features/library/domain/vocab_entry.dart';
import 'package:wordivate/features/library/domain/word_detail_state.dart';

import '../../core/database/vocab_entry_dao_test.dart';
import 'library_notifier_test.dart';

void main() {
  group('WordDetailNotifier Unit Test Suite', () {
    late FakeDatabase fakeDb;
    late VocabEntryDao dao;
    late MockLibraryRepository mockRepo;

    final testEntry = VocabEntry(
      id: 'entry-99',
      userId: 'user-1',
      headword: 'ephemeral',
      partOfSpeech: 'adjective',
      phonetic: '/ɪˈfɛm.ər.əl/',
      officialDefinition: 'Lasting for a very short time.',
      personalDefinition: 'Like a morning mist vanishing with the sun.',
      definitionOrigin: PersonalDefOrigin.userWritten,
      understandingFlag: UnderstandingFlag.ok,
      intervalDays: 4,
      createdAt: DateTime.parse('2026-10-20T10:00:00Z'),
      updatedAt: DateTime.parse('2026-10-20T10:00:00Z'),
    );

    final testDetail = EntryDetail(
      entry: testEntry,
      revisions: [
        EntryRevision(
          id: 'rev-1',
          entryId: 'entry-99',
          revNo: 1,
          changes: {'personal_definition': 'First rough thought.'},
          changedAt: DateTime.parse('2026-10-20T10:00:00Z'),
        ),
      ],
      originSession: OriginSessionInfo(
        sessionId: 'sess-1',
        wordText: 'ephemeral',
        startedAt: DateTime.parse('2026-10-20T09:50:00Z'),
        endedAt: DateTime.parse('2026-10-20T10:00:00Z'),
      ),
      conversationHistory: [
        HistoryMessage(
          seq: 1,
          role: 'user',
          content: 'What makes ephemeral different from temporary?',
          createdAt: DateTime.parse('2026-10-20T09:51:00Z'),
        ),
        HistoryMessage(
          seq: 2,
          role: 'assistant',
          content:
              'Notice the transience—ephemeral often describes beauty that inherently fades.',
          createdAt: DateTime.parse('2026-10-20T09:52:00Z'),
        ),
      ],
    );

    setUp(() {
      fakeDb = FakeDatabase();
      dao = VocabEntryDao(AppDatabase.instance, fakeDb);
      mockRepo = MockLibraryRepository();
    });

    test('loads aggregate detail, syncs into SQLite cache, and emits WordDetailLoaded',
        () async {
      mockRepo.entryDetailResult = testDetail;

      final notifier = WordDetailNotifier(
        wordId: 'entry-99',
        repository: mockRepo,
        dao: dao,
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(notifier.state, isA<WordDetailLoaded>());
      final loaded = notifier.state as WordDetailLoaded;
      expect(loaded.detail.entry.headword, 'ephemeral');
      expect(loaded.detail.revisions.length, 1);
      expect(loaded.detail.conversationHistory.length, 2);
      expect(fakeDb.storage.any((row) => row['id'] == 'entry-99'), isTrue);
    });

    test('offline fallback: displays SQLite cached entry if remote detail fetch fails',
        () async {
      fakeDb.storage.add(testEntry.toMap());
      mockRepo.entryDetailError =
          const NetworkFailure('Network connection timed out.');

      final notifier = WordDetailNotifier(
        wordId: 'entry-99',
        repository: mockRepo,
        dao: dao,
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(notifier.state, isA<WordDetailLoaded>());
      final loaded = notifier.state as WordDetailLoaded;
      expect(loaded.detail.entry.headword, 'ephemeral');
      expect(loaded.detail.entry.personalDefinition,
          'Like a morning mist vanishing with the sun.');
    });

    test('emits WordDetailError if both SQLite cache and remote fetch fail',
        () async {
      mockRepo.entryDetailError =
          const NotFoundFailure('Word not found in personal library.');

      final notifier = WordDetailNotifier(
        wordId: 'entry-unknown',
        repository: mockRepo,
        dao: dao,
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(notifier.state, isA<WordDetailError>());
      final error = notifier.state as WordDetailError;
      expect(error.message, contains('Word not found'));
    });

    test('updatePersonalFields updates server, SQLite, and refreshes revisions',
        () async {
      mockRepo.entryDetailResult = testDetail;
      final updatedEntry = testEntry.copyWith(
        personalDefinition: 'Updated personalized reflection.',
      );
      mockRepo.updateEntryResult = updatedEntry;

      final notifier = WordDetailNotifier(
        wordId: 'entry-99',
        repository: mockRepo,
        dao: dao,
      );

      await Future<void>.delayed(const Duration(milliseconds: 30));

      // Detail returned on subsequent refresh with 2 revisions
      mockRepo.entryDetailResult = testDetail.copyWith(
        entry: updatedEntry,
        revisions: [
          ...testDetail.revisions,
          EntryRevision(
            id: 'rev-2',
            entryId: 'entry-99',
            revNo: 2,
            changes: {'personal_definition': 'Updated personalized reflection.'},
            changedAt: DateTime.now(),
          ),
        ],
      );

      final success = await notifier.updatePersonalFields(
        personalDefinition: 'Updated personalized reflection.',
      );

      expect(success, isTrue);
      expect(notifier.state, isA<WordDetailLoaded>());
      final loaded = notifier.state as WordDetailLoaded;
      expect(loaded.detail.entry.personalDefinition,
          'Updated personalized reflection.');
      expect(loaded.detail.revisions.length, 2);
    });

    test('deleteWord deletes from remote repository and SQLite cache', () async {
      fakeDb.storage.add(testEntry.toMap());
      mockRepo.entryDetailResult = testDetail;

      final notifier = WordDetailNotifier(
        wordId: 'entry-99',
        repository: mockRepo,
        dao: dao,
      );

      await Future<void>.delayed(const Duration(milliseconds: 30));

      final success = await notifier.deleteWord();

      expect(success, isTrue);
      expect(notifier.state, isA<WordDetailDeleted>());
      expect(mockRepo.lastDeletedId, 'entry-99');
      expect(fakeDb.lastDeleteWhere, 'id = ?');
      expect(fakeDb.lastDeleteArgs, ['entry-99']);
    });
  });
}
