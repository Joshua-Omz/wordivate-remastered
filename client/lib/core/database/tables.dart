/// SQLite table schemas and column definitions for offline availability.
class Tables {
  Tables._();

  // Table Names
  static const String cachedVocabEntries = 'cached_vocab_entries';
  static const String cachedDueWords = 'cached_due_words';
  static const String pendingReviews = 'pending_reviews';
  static const String unsentDrafts = 'unsent_message_drafts';

  // 1. Cached Vocabulary Entries (Offline Library)
  static const String createCachedVocabEntriesTable = '''
    CREATE TABLE $cachedVocabEntries (
      id TEXT PRIMARY KEY,
      user_id TEXT NOT NULL,
      headword TEXT NOT NULL,
      part_of_speech TEXT,
      phonetic TEXT,
      official_definition TEXT NOT NULL,
      personal_definition TEXT NOT NULL,
      definition_origin TEXT NOT NULL,
      understanding_flag TEXT NOT NULL,
      discrepancy_note TEXT,
      next_review_at TEXT,
      interval_days INTEGER NOT NULL DEFAULT 1,
      repetitions INTEGER NOT NULL DEFAULT 0,
      ease_factor REAL NOT NULL DEFAULT 2.5,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    );
  ''';

  // 2. Cached Due Words (Offline Flashcards)
  static const String createCachedDueWordsTable = '''
    CREATE TABLE $cachedDueWords (
      id TEXT PRIMARY KEY,
      user_id TEXT NOT NULL,
      headword TEXT NOT NULL,
      part_of_speech TEXT,
      phonetic TEXT,
      official_definition TEXT NOT NULL,
      personal_definition TEXT NOT NULL,
      next_review_at TEXT NOT NULL,
      interval_days INTEGER NOT NULL DEFAULT 1,
      ease_factor REAL NOT NULL DEFAULT 2.5,
      repetitions INTEGER NOT NULL DEFAULT 0
    );
  ''';

  // 3. Pending Reviews Queue (Offline SRS rating synchronization)
  static const String createPendingReviewsTable = '''
    CREATE TABLE $pendingReviews (
      id TEXT PRIMARY KEY,
      vocab_entry_id TEXT NOT NULL,
      score INTEGER NOT NULL,
      review_duration_ms INTEGER,
      created_at TEXT NOT NULL,
      sync_status TEXT NOT NULL DEFAULT 'pending'
    );
  ''';

  // 4. Unsent Message Drafts (Offline Socratic chat resilience)
  static const String createUnsentDraftsTable = '''
    CREATE TABLE $unsentDrafts (
      id TEXT PRIMARY KEY,
      session_id TEXT NOT NULL,
      content TEXT NOT NULL,
      created_at TEXT NOT NULL
    );
  ''';

  // Indices for rapid lookups and searches
  static const List<String> createIndices = [
    'CREATE INDEX IF NOT EXISTS idx_vocab_user_headword ON $cachedVocabEntries(user_id, headword);',
    'CREATE INDEX IF NOT EXISTS idx_vocab_understanding ON $cachedVocabEntries(understanding_flag);',
    'CREATE INDEX IF NOT EXISTS idx_due_user ON $cachedDueWords(user_id);',
    'CREATE INDEX IF NOT EXISTS idx_pending_reviews_status ON $pendingReviews(sync_status);',
  ];
}
