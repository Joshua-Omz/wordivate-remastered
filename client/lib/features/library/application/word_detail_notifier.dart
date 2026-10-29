// Purpose: Application StateNotifier managing Word Detail view, optimistic edits, and deletions.
// Architecture: client/lib/features/library/application/word_detail_notifier.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/dao/vocab_entry_dao.dart';
import '../../../core/network/failure.dart';
import '../data/library_repository.dart';
import '../domain/entry_detail.dart';
import '../domain/vocab_entry.dart';
import '../domain/word_detail_state.dart';
import 'library_notifier.dart';

/// StateNotifier managing the inspection, editing, and deletion of a single vocabulary entry.
class WordDetailNotifier extends StateNotifier<WordDetailState> {
  final String wordId;
  final LibraryRepository _repository;
  final VocabEntryDao _dao;
  final Ref? _ref;

  WordDetailNotifier({
    required this.wordId,
    required LibraryRepository repository,
    required VocabEntryDao dao,
    Ref? ref,
  })  : _repository = repository,
        _dao = dao,
        _ref = ref,
        super(const WordDetailInitial()) {
    loadDetail();
  }

  /// Loads full detail payload (including revisions and conversational history).
  Future<void> loadDetail() async {
    state = const WordDetailLoading();

    // Check local SQLite first for offline fallback
    VocabEntry? cachedEntry;
    try {
      cachedEntry = await _dao.getEntryById(wordId);
    } catch (_) {}

    try {
      final detail = await _repository.getEntryDetail(wordId);
      // Synchronize cached entry in SQLite
      await _dao.upsertEntry(detail.entry);
      state = WordDetailLoaded(detail: detail);
    } on Failure catch (f) {
      if (cachedEntry != null) {
        // Fallback to local SQLite snapshot if network fails
        state = WordDetailLoaded(
          detail: EntryDetail(
            entry: cachedEntry,
            revisions: [],
            originSession: OriginSessionInfo(
              sessionId: cachedEntry.originSessionId ?? '',
              wordText: cachedEntry.headword,
              startedAt: cachedEntry.createdAt,
              endedAt: cachedEntry.createdAt,
            ),
            conversationHistory: [],
          ),
        );
      } else {
        state = WordDetailError(message: f.message);
      }
    } catch (e) {
      if (cachedEntry != null) {
        state = WordDetailLoaded(
          detail: EntryDetail(
            entry: cachedEntry,
            revisions: [],
            originSession: OriginSessionInfo(
              sessionId: cachedEntry.originSessionId ?? '',
              wordText: cachedEntry.headword,
              startedAt: cachedEntry.createdAt,
              endedAt: cachedEntry.createdAt,
            ),
            conversationHistory: [],
          ),
        );
      } else {
        state = WordDetailError(message: e.toString());
      }
    }
  }

  /// Updates personal definition or contextual notes and registers a server revision.
  Future<bool> updatePersonalFields({
    String? personalDefinition,
    String? exampleSentence,
    String? contextualNotes,
    UnderstandingFlag? understandingFlag,
  }) async {
    final current = state;
    if (current is! WordDetailLoaded) return false;

    state = WordDetailUpdating(detail: current.detail);

    try {
      final updatedEntry = await _repository.updateEntry(
        wordId,
        personalDefinition: personalDefinition,
        exampleSentence: exampleSentence,
        contextualNotes: contextualNotes,
        understandingFlag: understandingFlag,
      );

      // Persist update in local SQLite
      await _dao.upsertEntry(updatedEntry);

      // Fetch fresh detail to receive the newly created EntryRevision record
      final freshDetail = await _repository.getEntryDetail(wordId);
      state = WordDetailLoaded(detail: freshDetail);

      // Refresh the library list so changes reflect immediately
      _ref?.read(libraryNotifierProvider.notifier).refresh();
      return true;
    } on Failure catch (f) {
      state = WordDetailError(
        message: f.message,
        previousDetail: current.detail,
      );
      return false;
    } catch (e) {
      state = WordDetailError(
        message: e.toString(),
        previousDetail: current.detail,
      );
      return false;
    }
  }

  /// Permanently deletes the entry from server and SQLite cache.
  Future<bool> deleteWord() async {
    final current = state;
    try {
      await _repository.deleteEntry(wordId);
      await _dao.deleteEntry(wordId);

      // Remove from LibraryNotifier state
      _ref?.read(libraryNotifierProvider.notifier).removeEntryLocally(wordId);

      state = WordDetailDeleted(wordId: wordId);
      return true;
    } on Failure catch (f) {
      state = WordDetailError(
        message: f.message,
        previousDetail: current is WordDetailLoaded ? current.detail : null,
      );
      return false;
    } catch (e) {
      state = WordDetailError(
        message: e.toString(),
        previousDetail: current is WordDetailLoaded ? current.detail : null,
      );
      return false;
    }
  }
}

/// Family provider mapping each wordId to its isolated WordDetailNotifier.
final wordDetailNotifierProvider = StateNotifierProvider.family<
    WordDetailNotifier, WordDetailState, String>((ref, wordId) {
  final repository = ref.watch(libraryRepositoryProvider);
  final dao = ref.watch(vocabEntryDaoProvider);

  return WordDetailNotifier(
    wordId: wordId,
    repository: repository,
    dao: dao,
    ref: ref,
  );
});
