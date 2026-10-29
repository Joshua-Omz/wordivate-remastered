// Purpose: Sealed state hierarchy for the Word Detail and revision inspection screen.
// Architecture: client/lib/features/library/domain/word_detail_state.dart

import 'entry_detail.dart';

/// Sealed class hierarchy representing the UI state for viewing and editing a single word.
sealed class WordDetailState {
  const WordDetailState();
}

/// Initial state prior to fetching word details.
class WordDetailInitial extends WordDetailState {
  const WordDetailInitial();
}

/// Loading state while fetching details and revisions.
class WordDetailLoading extends WordDetailState {
  const WordDetailLoading();
}

/// Loaded state with full aggregate details and conversation history.
class WordDetailLoaded extends WordDetailState {
  final EntryDetail detail;

  const WordDetailLoaded({required this.detail});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WordDetailLoaded &&
          runtimeType == other.runtimeType &&
          detail == other.detail;

  @override
  int get hashCode => detail.hashCode;
}

/// Mutating state when updating personal understanding or notes.
class WordDetailUpdating extends WordDetailState {
  final EntryDetail detail;

  const WordDetailUpdating({required this.detail});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WordDetailUpdating &&
          runtimeType == other.runtimeType &&
          detail == other.detail;

  @override
  int get hashCode => detail.hashCode;
}

/// Deletion state indicating the word has been deleted from the personal library.
class WordDetailDeleted extends WordDetailState {
  final String wordId;

  const WordDetailDeleted({required this.wordId});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WordDetailDeleted &&
          runtimeType == other.runtimeType &&
          wordId == other.wordId;

  @override
  int get hashCode => wordId.hashCode;
}

/// Error state if detail fetch or mutation fails.
class WordDetailError extends WordDetailState {
  final String message;
  final EntryDetail? previousDetail;

  const WordDetailError({
    required this.message,
    this.previousDetail,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WordDetailError &&
          runtimeType == other.runtimeType &&
          message == other.message &&
          previousDetail == other.previousDetail;

  @override
  int get hashCode => message.hashCode ^ previousDetail.hashCode;
}
