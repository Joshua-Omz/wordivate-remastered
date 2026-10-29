// Purpose: Multi-dimensional search and filtering parameters for the vocabulary library.
// Architecture: client/lib/features/library/domain/library_filter.dart

import 'vocab_entry.dart';

/// Supported sorting options for browsing library entries.
enum LibrarySortOrder {
  dateDesc,
  dateAsc,
  headwordAsc;

  String get label {
    switch (this) {
      case LibrarySortOrder.dateDesc:
        return 'Recently Added';
      case LibrarySortOrder.dateAsc:
        return 'Oldest First';
      case LibrarySortOrder.headwordAsc:
        return 'Alphabetical (A-Z)';
    }
  }
}

/// Immutable state containing current search query, filters, and sort options.
class LibraryFilter {
  final String query;
  final String? partOfSpeech;
  final UnderstandingFlag? understandingFlag;
  final LibrarySortOrder sortOrder;

  const LibraryFilter({
    this.query = '',
    this.partOfSpeech,
    this.understandingFlag,
    this.sortOrder = LibrarySortOrder.dateDesc,
  });

  bool get hasActiveFilters =>
      query.trim().isNotEmpty ||
      partOfSpeech != null ||
      understandingFlag != null;

  LibraryFilter copyWith({
    String? query,
    String? partOfSpeech,
    bool clearPartOfSpeech = false,
    UnderstandingFlag? understandingFlag,
    bool clearUnderstandingFlag = false,
    LibrarySortOrder? sortOrder,
  }) {
    return LibraryFilter(
      query: query ?? this.query,
      partOfSpeech:
          clearPartOfSpeech ? null : (partOfSpeech ?? this.partOfSpeech),
      understandingFlag: clearUnderstandingFlag
          ? null
          : (understandingFlag ?? this.understandingFlag),
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LibraryFilter &&
          runtimeType == other.runtimeType &&
          query == other.query &&
          partOfSpeech == other.partOfSpeech &&
          understandingFlag == other.understandingFlag &&
          sortOrder == other.sortOrder;

  @override
  int get hashCode =>
      query.hashCode ^
      partOfSpeech.hashCode ^
      understandingFlag.hashCode ^
      sortOrder.hashCode;
}
