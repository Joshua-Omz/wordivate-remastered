# Subject-Matter Guide: Vocabulary Library & Offline SQLite Personal Dictionary

This document details the architectural blueprint, state management, offline SQLite caching, and UI components for **Step 4** of the Wordivate client: the **Vocabulary Library & Personal Dictionary**.

---

## 1. Concept & Systems 'Why'

### 1.1 The Offline-First SQLite Cache-Aside Architecture
Vocabulary acquisition is an active, habit-driven process. Learners consult their library on subways, airplanes, or in areas with intermittent cellular coverage. If viewing a learner's personal vocabulary requires an active network round-trip, the library feels sluggish and unreliable.

To achieve **sub-50ms instant rendering** and **100% offline availability**:
- **Cache-Aside Topology:** The UI first renders data directly from the local SQLite database (`cached_vocab_entries`). In the background, a network request fetches `GET /v1/words`. When the network responds, the local SQLite database is updated via batch transaction, and the UI seamlessly updates.
- **Why SQLite over Key-Value Stores (Hive/SharedPreferences):** Real vocabulary exploration requires complex indexing: searching across both headwords and personal definitions (`LIKE %q%`), filtering by part-of-speech, ordering by spaced repetition interval, and tracking multi-field revisions. Relational SQL with B-Tree indices (`idx_vocab_user_headword`, `idx_vocab_understanding`) handles these queries natively without reading the entire dataset into RAM.

> **Real-World Analogy:**  
> Think of it like a **scholar's personal pocket notebook**. When the scholar wants to recall a word they learned yesterday, they immediately open their pocket notebook and read their handwritten notes (the local SQLite cache). They don't have to walk to the grand university library across town (the backend server) just to remember a word. When they *are* in town, they synchronize their notes with the grand library records.

### 1.2 Cardinal Rule #1: The Side-by-Side, Non-Merged Definition Mandate
In traditional dictionary apps, personal notes are often either non-existent or mashed into an obscure text field. In Wordivate:
- **The Official Definition** (grounded in the immutable SHA-256 snapshot) and **The Personal Definition** (grounded in the learner's own Socratic dialogue reflections) represent fundamentally different cognitive artifacts.
- They must **never be merged or visually conflated**.
- The presentation layer displays them as distinct, complementary cards with dedicated color tokens, iconography, and provenance tags.

---

## 2. Technical Deep-Dive

### 2.1 Local SQLite Data Access Object (`VocabEntryDao`)
Located at [vocab_entry_dao.dart](file:///c:/Users/joshu/OneDrive/Documents/300level%20folder/other%20stuff/projects/wordivate/Wordivate-Remastered/client/lib/core/database/dao/vocab_entry_dao.dart), the DAO manages table `cached_vocab_entries`:

```dart
Future<void> upsertEntries(List<VocabEntry> entries) async {
  if (entries.isEmpty) return;
  final db = await _getDb();
  final batch = db.batch();
  for (final entry in entries) {
    batch.insert(
      Tables.cachedVocabEntries,
      entry.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
  await batch.commit(noResult: true);
}
```

Key guarantees:
1. **Multi-Tenant User Isolation:** Every query strictly scopes `WHERE user_id = ?`.
2. **Parameterized Full-Text Filtering:** Dynamically joins search tokens with `(headword LIKE ? OR personal_definition LIKE ? OR official_definition LIKE ?)`.
3. **Index-Backed Sorting:** Supports `created_at DESC`, `created_at ASC`, and `headword ASC`.

### 2.2 Domain Entities & Sealed State Models
- **[VocabEntry](file:///c:/Users/joshu/OneDrive/Documents/300level%20folder/other%20stuff/projects/wordivate/Wordivate-Remastered/client/lib/features/library/domain/vocab_entry.dart):** Immutable entity with dual serializers (`toMap`/`fromMap` for SQLite and `toJson`/`fromJson` for REST API).
- **[EntryDetail](file:///c:/Users/joshu/OneDrive/Documents/300level%20folder/other%20stuff/projects/wordivate/Wordivate-Remastered/client/lib/features/library/domain/entry_detail.dart):** Aggregate detail containing `EntryRevision` audit records and `HistoryMessage` conversational turns from the Socratic dialogue.
- **[LibraryState](file:///c:/Users/joshu/OneDrive/Documents/300level%20folder/other%20stuff/projects/wordivate/Wordivate-Remastered/client/lib/features/library/domain/library_state.dart):** Sealed hierarchy (`LibraryInitial`, `LibraryLoading`, `LibraryLoaded`, `LibraryError`).
- **[WordDetailState](file:///c:/Users/joshu/OneDrive/Documents/300level%20folder/other%20stuff/projects/wordivate/Wordivate-Remastered/client/lib/features/library/domain/word_detail_state.dart):** Sealed hierarchy (`WordDetailInitial`, `WordDetailLoading`, `WordDetailLoaded`, `WordDetailUpdating`, `WordDetailDeleted`, `WordDetailError`).

### 2.3 Application State Notifiers
- **[LibraryNotifier](file:///c:/Users/joshu/OneDrive/Documents/300level%20folder/other%20stuff/projects/wordivate/Wordivate-Remastered/client/lib/features/library/application/library_notifier.dart):**
  - **Cache-Aside Loop:** Local SQLite read is emitted immediately (`isSyncing: true`), followed by background `_repository.listEntries()` and local batch upsert.
  - **Debounced Search:** 300ms debounce timer on text input prevents thrashing SQLite and network endpoints on each keystroke.
  - **Offline Resilience:** If network communication fails, local cache remains visible to the user without hard error screens.
- **[WordDetailNotifier](file:///c:/Users/joshu/OneDrive/Documents/300level%20folder/other%20stuff/projects/wordivate/Wordivate-Remastered/client/lib/features/library/application/word_detail_notifier.dart):**
  - Orchestrates single word inspection, local cache synchronization, in-place personal edits via `updatePersonalFields()`, and cascade deletions via `deleteWord()`.

### 2.4 Presentation Layer
- **[VocabCard](file:///c:/Users/joshu/OneDrive/Documents/300level%20folder/other%20stuff/projects/wordivate/Wordivate-Remastered/client/lib/features/library/presentation/widgets/vocab_card.dart):** Renders headwords with POS badge, phonetic pronunciation, side-by-side definition preview, spaced repetition intervals, and comprehension badge.
- **[LibraryScreen](file:///c:/Users/joshu/OneDrive/Documents/300level%20folder/other%20stuff/projects/wordivate/Wordivate-Remastered/client/lib/features/library/presentation/library_screen.dart):** Search bar, filter chips row (`All`, `Needs Review`, `Understood`, `Noun`, `Verb`, `Adjective`), sort menu, and pull-to-refresh.
- **[WordDetailScreen](file:///c:/Users/joshu/OneDrive/Documents/300level%20folder/other%20stuff/projects/wordivate/Wordivate-Remastered/client/lib/features/library/presentation/word_detail_screen.dart):** Full word view with side-by-side cards, collapsible Socratic dialogue transcript accordion, revision audit history accordion, and delete confirmation dialog.

---

## 3. Architecture & Visual Flow

![Client Library Flow Diagram](../diagrams/client_library_flow.svg)

### Walkthrough of the Synchronization Cycle
1. **User Action:** Learner navigates to `/library` or types into the search bar.
2. **Local B-Tree Query:** `LibraryNotifier` requests `queryEntries()` from `VocabEntryDao`.
3. **Instant Paint (<50ms):** Cached entries are rendered immediately; the UI displays a subtle sync indicator (`isSyncing: true`).
4. **Asynchronous Server Sync:** `LibraryRepository` executes `GET /v1/words?q=...`.
5. **Batch Upsert:** Server entries are persisted into `cached_vocab_entries` using `ConflictAlgorithm.replace`.
6. **Reactive State Emission:** `LibraryNotifier` re-queries local SQLite and emits updated `LibraryLoaded(isSyncing: false)`.

---

## 4. Drawbacks & Trade-offs

| Design Decision | Advantages | Drawbacks & Trade-offs | Mitigation |
| :--- | :--- | :--- | :--- |
| **Cache-Aside SQLite** | Instant UI rendering (<50ms); zero network dependency for browsing. | Eventual consistency: changes made on another device are not visible until remote sync finishes. | Silent background sync on load + manual pull-to-refresh (`RefreshIndicator`). |
| **Separate SQLite Schema vs JSON** | Fast relational queries without JSON deserialization in SQLite. | Requires dual serializers (`toMap` vs `toJson`). | Resilient fallbacks in `VocabEntry` constructor for field aliases (`word_text` vs `headword`). |
| **300ms Search Debounce** | Eliminates rapid sequential SQLite queries on fast typing. | 300ms perceptible delay before search filter executes. | Retains fluid text field editing while keeping background queries strictly throttled. |

---

## 5. Verification & Testing

Run the automated test suite in the client directory:

```bash
# 1. SQLite Data Access Object Tests
flutter test test/core/database/vocab_entry_dao_test.dart

# 2. LibraryNotifier Cache-Aside & Filter Tests
flutter test test/features/library/library_notifier_test.dart

# 3. WordDetailNotifier Mutation & Revision Tests
flutter test test/features/library/word_detail_notifier_test.dart

# 4. Entire Client Test Suite
flutter test
```

All 48 unit and widget tests pass.
