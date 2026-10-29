// Purpose: Application StateNotifier managing Vocabulary Library state, cache-aside SQLite sync, and search debouncing.
// Architecture: client/lib/features/library/application/library_notifier.dart

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/dao/vocab_entry_dao.dart';
import '../../../core/network/failure.dart';
import '../../auth/domain/auth_state.dart';
import '../../auth/presentation/auth_notifier.dart';
import '../data/library_repository.dart';
import '../domain/library_filter.dart';
import '../domain/library_state.dart';
import '../domain/vocab_entry.dart';

/// StateNotifier orchestrating the Vocabulary Library screen.
/// Implements cache-aside synchronization: instant local SQLite rendering + background network sync.
class LibraryNotifier extends StateNotifier<LibraryState> {
  final LibraryRepository _repository;
  final VocabEntryDao _dao;
  final String _userId;

  LibraryFilter _filter = const LibraryFilter();
  Timer? _debounceTimer;

  LibraryNotifier({
    required LibraryRepository repository,
    required VocabEntryDao dao,
    required String userId,
  })  : _repository = repository,
        _dao = dao,
        _userId = userId,
        super(const LibraryInitial()) {
    if (_userId.isNotEmpty) {
      loadLibrary();
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }

  /// Current active search and filter options.
  LibraryFilter get filter => _filter;

  /// Loads library entries following the cache-aside strategy:
  /// 1. Immediately renders cached SQLite entries (<50ms).
  /// 2. Dispatches asynchronous network fetch to GET /v1/words.
  /// 3. Upserts server payload into SQLite and updates UI.
  Future<void> loadLibrary({bool forceRemote = false}) async {
    if (_userId.isEmpty) return;

    // 1. Instant Cache-Aside Read
    List<VocabEntry> cached = [];
    try {
      cached = await _dao.queryEntries(
        userId: _userId,
        query: _filter.query,
        partOfSpeech: _filter.partOfSpeech,
        understandingFlag: _filter.understandingFlag,
        sortOrder: _filter.sortOrder,
      );

      if (cached.isNotEmpty) {
        state = LibraryLoaded(
          entries: cached,
          filter: _filter,
          isSyncing: true,
        );
      } else if (!forceRemote) {
        state = const LibraryLoading();
      }
    } catch (_) {
      // In case of SQLite read failure, proceed directly to network fetch
      state = const LibraryLoading();
    }

    // 2. Background Remote Fetch
    try {
      final remoteEntries = await _repository.listEntries(
        query: _filter.query.isNotEmpty ? _filter.query : null,
        partOfSpeech: _filter.partOfSpeech,
        understandingFlag: _filter.understandingFlag,
      );

      // Batch persist fresh server records into local SQLite
      await _dao.upsertEntries(remoteEntries);

      // Re-query local SQLite to ensure consistent sort and local index filtering
      final updatedLocal = await _dao.queryEntries(
        userId: _userId,
        query: _filter.query,
        partOfSpeech: _filter.partOfSpeech,
        understandingFlag: _filter.understandingFlag,
        sortOrder: _filter.sortOrder,
      );

      state = LibraryLoaded(
        entries: updatedLocal.isNotEmpty ? updatedLocal : remoteEntries,
        filter: _filter,
        isSyncing: false,
      );
    } on Failure catch (f) {
      // Offline Resilience: If local cache is populated, remain in LibraryLoaded without disrupting user
      if (cached.isNotEmpty) {
        state = LibraryLoaded(
          entries: cached,
          filter: _filter,
          isSyncing: false,
        );
      } else {
        state = LibraryError(message: f.message);
      }
    } catch (e) {
      if (cached.isNotEmpty) {
        state = LibraryLoaded(
          entries: cached,
          filter: _filter,
          isSyncing: false,
        );
      } else {
        state = LibraryError(message: e.toString());
      }
    }
  }

  /// Sets search query with 300ms debounce to avoid overwhelming SQLite and network on every keystroke.
  void setSearchQuery(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      _filter = _filter.copyWith(query: query);
      _applyFilterAndQuery();
    });
  }

  /// Updates part-of-speech filter chip.
  void setPartOfSpeech(String? pos) {
    if (pos == null) {
      _filter = _filter.copyWith(clearPartOfSpeech: true);
    } else {
      _filter = _filter.copyWith(partOfSpeech: pos);
    }
    _applyFilterAndQuery();
  }

  /// Toggles understanding flag filter chip ('ok' vs 'needs_review').
  void setUnderstandingFlag(UnderstandingFlag? flag) {
    if (flag == null) {
      _filter = _filter.copyWith(clearUnderstandingFlag: true);
    } else {
      _filter = _filter.copyWith(understandingFlag: flag);
    }
    _applyFilterAndQuery();
  }

  /// Updates sort order for vocabulary headwords or dates.
  void setSortOrder(LibrarySortOrder sortOrder) {
    _filter = _filter.copyWith(sortOrder: sortOrder);
    _applyFilterAndQuery();
  }

  /// Resets all active filters and queries.
  void clearFilters() {
    _filter = const LibraryFilter();
    _applyFilterAndQuery();
  }

  /// Pull-to-refresh action forcing an immediate server synchronization.
  Future<void> refresh() async {
    final currentState = state;
    if (currentState is LibraryLoaded) {
      state = currentState.copyWith(isSyncing: true);
    }
    await loadLibrary(forceRemote: true);
  }

  /// Removes an entry locally from state and SQLite cache after deletion.
  Future<void> removeEntryLocally(String id) async {
    try {
      await _dao.deleteEntry(id);
      final currentState = state;
      if (currentState is LibraryLoaded) {
        final updatedList =
            currentState.entries.where((e) => e.id != id).toList();
        state = currentState.copyWith(entries: updatedList);
      }
    } catch (_) {}
  }

  /// Helper applying the current filter to local SQLite immediately, then triggering remote sync.
  Future<void> _applyFilterAndQuery() async {
    try {
      final cached = await _dao.queryEntries(
        userId: _userId,
        query: _filter.query,
        partOfSpeech: _filter.partOfSpeech,
        understandingFlag: _filter.understandingFlag,
        sortOrder: _filter.sortOrder,
      );

      state = LibraryLoaded(
        entries: cached,
        filter: _filter,
        isSyncing: true,
      );

      // Trigger background sync with server
      final remote = await _repository.listEntries(
        query: _filter.query.isNotEmpty ? _filter.query : null,
        partOfSpeech: _filter.partOfSpeech,
        understandingFlag: _filter.understandingFlag,
      );

      await _dao.upsertEntries(remote);

      final fresh = await _dao.queryEntries(
        userId: _userId,
        query: _filter.query,
        partOfSpeech: _filter.partOfSpeech,
        understandingFlag: _filter.understandingFlag,
        sortOrder: _filter.sortOrder,
      );

      state = LibraryLoaded(
        entries: fresh.isNotEmpty ? fresh : remote,
        filter: _filter,
        isSyncing: false,
      );
    } on Failure catch (_) {
      // Retain local results on network failure
      final currentState = state;
      if (currentState is LibraryLoaded) {
        state = currentState.copyWith(isSyncing: false);
      }
    } catch (_) {}
  }
}

/// Central Riverpod provider for LibraryNotifier, reactively watching auth changes.
final libraryNotifierProvider =
    StateNotifierProvider<LibraryNotifier, LibraryState>((ref) {
  final repository = ref.watch(libraryRepositoryProvider);
  final dao = ref.watch(vocabEntryDaoProvider);
  final authState = ref.watch(authNotifierProvider);
  final userId = authState is Authenticated ? authState.user.id : '';

  return LibraryNotifier(
    repository: repository,
    dao: dao,
    userId: userId,
  );
});
