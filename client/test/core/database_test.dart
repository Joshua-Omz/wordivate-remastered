import 'package:flutter_test/flutter_test.dart';
import 'package:wordivate/core/database/tables.dart';

void main() {
  group('Database Schema & Tables Test Suite', () {
    test('Tables defines all 4 required offline tables and indices', () {
      expect(Tables.cachedVocabEntries, 'cached_vocab_entries');
      expect(Tables.cachedDueWords, 'cached_due_words');
      expect(Tables.pendingReviews, 'pending_reviews');
      expect(Tables.unsentDrafts, 'unsent_message_drafts');

      // Verify DDL includes critical columns
      expect(Tables.createCachedVocabEntriesTable.contains('official_definition'), isTrue);
      expect(Tables.createCachedVocabEntriesTable.contains('personal_definition'), isTrue);
      expect(Tables.createCachedVocabEntriesTable.contains('understanding_flag'), isTrue);
      expect(Tables.createCachedVocabEntriesTable.contains('discrepancy_note'), isTrue);

      expect(Tables.createCachedDueWordsTable.contains('next_review_at'), isTrue);
      expect(Tables.createCachedDueWordsTable.contains('ease_factor'), isTrue);

      expect(Tables.createPendingReviewsTable.contains('vocab_entry_id'), isTrue);
      expect(Tables.createPendingReviewsTable.contains('sync_status'), isTrue);

      expect(Tables.createIndices.length, 4);
    });
  });
}
