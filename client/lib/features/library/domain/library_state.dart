// Purpose: Sealed state representations for the Vocabulary Library screen.
// Architecture: client/lib/features/library/domain/library_state.dart

import 'library_filter.dart';
import 'vocab_entry.dart';

/// Sealed class hierarchy representing the UI state of the vocabulary library.
sealed class LibraryState {
  const LibraryState();
}

/// Initial state before any cache or network fetch begins.
class LibraryInitial extends LibraryState {
  const LibraryInitial();
}

/// Loading state when initializing library data.
class LibraryLoading extends LibraryState {
  const LibraryLoading();
}

/// Loaded state containing entries, active filter, and sync status.
class LibraryLoaded extends LibraryState {
  final List<VocabEntry> entries;
  final LibraryFilter filter;
  final bool isSyncing;

  const LibraryLoaded({
    required this.entries,
    required this.filter,
    this.isSyncing = false,
  });

  LibraryLoaded copyWith({
    List<VocabEntry>? entries,
    LibraryFilter? filter,
    bool? isSyncing,
  }) {
    return LibraryLoaded(
      entries: entries ?? this.entries,
      filter: filter ?? this.filter,
      isSyncing: isSyncing ?? this.isSyncing,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LibraryLoaded &&
          runtimeType == other.runtimeType &&
          entries == other.entries &&
          filter == other.filter &&
          isSyncing == other.isSyncing;

  @override
  int get hashCode => entries.hashCode ^ filter.hashCode ^ isSyncing.hashCode;
}

/// Error state when both local cache and remote network query fail.
class LibraryError extends LibraryState {
  final String message;
  final List<VocabEntry> fallbackEntries;

  const LibraryError({
    required this.message,
    this.fallbackEntries = const [],
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LibraryError &&
          runtimeType == other.runtimeType &&
          message == other.message &&
          fallbackEntries == other.fallbackEntries;

  @override
  int get hashCode => message.hashCode ^ fallbackEntries.hashCode;
}
