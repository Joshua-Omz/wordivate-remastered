# Implementation Plan: Step 4 — Vocabulary Library & Offline SQLite Personal Dictionary

This implementation plan details the architectural blueprint, state management, offline SQLite caching, and UI components for **Step 4** of the Wordivate frontend roadmap: the **Vocabulary Library & Personal Dictionary**.

---

## 1. Architectural Philosophy & Mentorship Foundations

### 1.1 Why Offline-First SQLite Cache-Aside Architecture?
Vocabulary acquisition is an active, habit-driven process. Learners consult their library on subways, airplanes, or in areas with intermittent cellular coverage. If viewing a learner's personal vocabulary requires an active network round-trip, the library feels sluggish and unreliable.

To achieve **sub-100ms instant rendering** and **100% offline availability**:
- **Cache-Aside Topology:** The UI first renders data directly from the local SQLite database (`cached_vocab_entries`). In the background, a network request fetches `GET /v1/words`. When the network responds, the local SQLite database is updated via batch transaction, and the UI seamlessly updates.
- **Why SQLite over Key-Value Stores (Hive/SharedPreferences):** Real vocabulary exploration requires complex indexing: searching across both headwords and personal definitions (`LIKE %q%`), filtering by part-of-speech, ordering by spaced repetition interval, and tracking multi-field revisions. Relational SQL with B-Tree indices (`idx_vocab_user_headword`, `idx_vocab_understanding`) handles these queries natively without reading the entire dataset into RAM.

> **Real-World Analogy:**  
> Think of it like a **scholar's personal pocket notebook**. When the scholar wants to recall a word they learned yesterday, they immediately open their pocket notebook and read their handwritten notes (the local SQLite cache). They don't have to walk to the grand university library across town (the backend server) just to remember a word. When they *are* in town, they synchronize their notes with the grand library records.

### 1.2 Cardinal Rule #1: The Side-by-Side, Non-Merged Definition Mandate
In traditional dictionary apps, personal notes are often either non-existent or mashed into an obscure text field. In Wordivate:
- **The Official Definition** (grounded in the immutable SHA-256 snapshot) and **The Personal Definition** (grounded in the learner's own Socratic dialogue reflections) represent fundamentally different cognitive artifacts.
- They must **never be merged or visually conflated**.
- The presentation layer must display them as distinct, complementary cards with dedicated color tokens and iconography.

---

## 2. Proposed Implementation Components

### 2.1 Domain Layer (`client/lib/features/library/domain/`)
- **`VocabEntry`**: Immutable entity mapping all backend and SQLite columns:
  - `id`, `userId`, `wordText`, `headwordKey`, `senseKey`, `senseLabel`, `partOfSpeech`, `snapshotId`, `officialDefinition`, `personalDefinition`, `personalDefOrigin`, `exampleSentence`, `contextualNotes`, `understandingFlag`, `discrepancyNote`, `originSessionId`, `createdAt`, `updatedAt`, `nextReviewAt`, `intervalDays`, `easeFactor`, `repetitions`.
  - Helper methods: `toMap()` / `fromMap()` for SQLite and `fromJson()` / `toJson()` for REST API.
- **`EntryDetail`**: Full entry view including `EntryRevision` audit records and `HistoryMessage` conversational transcript turns.
- **`LibraryFilter`**: Filter state holding `query`, `partOfSpeech`, `understandingFlag` (`ok` / `needs_review`), and sort order.
- **`LibraryState`**: Sealed class (`LibraryLoading`, `LibraryLoaded`, `LibraryError`).
- **`WordDetailState`**: Sealed class (`WordDetailLoading`, `WordDetailLoaded`, `WordDetailUpdating`, `WordDetailError`).

### 2.2 Data Layer (`client/lib/features/library/data/`)
- **`VocabEntryDao` (`client/lib/core/database/dao/vocab_entry_dao.dart`)**:
  - `upsertEntries(List<VocabEntry> entries)`: Atomic batch insertion/update.
  - `upsertEntry(VocabEntry entry)`: Single item upsert.
  - `queryEntries(String userId, {String? query, String? partOfSpeech, String? understandingFlag, int limit, int offset})`: Fast parameterized SQL query.
  - `getEntryById(String id)`: Point lookup.
  - `deleteEntry(String id)`: Local row deletion.
- **`LibraryRepository` & `LibraryRepositoryImpl`**:
  - `listEntries({String? query, String? pos, String? flag, int limit, int offset})`: Calls `GET /v1/words`.
  - `getEntryDetail(String id)`: Calls `GET /v1/words/$id`.
  - `updateEntry(String id, {String? personalDefinition, String? exampleSentence, String? contextualNotes, String? understandingFlag})`: Calls `PATCH /v1/words/$id`.
  - `deleteEntry(String id)`: Calls `DELETE /v1/words/$id`.

### 2.3 Application Layer (`client/lib/features/library/application/`)
- **`LibraryNotifier` (`libraryNotifierProvider`)**:
  - Orchestrates cache-aside sync: loads SQLite records immediately, issues background remote fetch, updates SQLite, and emits loaded state.
  - Implements 300ms debounced search filtering.
  - Handles filter chip toggles (`All`, `Needs Review`, `OK`, `Noun`, `Verb`, `Adjective`).
  - Supports pull-to-refresh.
- **`WordDetailNotifier` (`wordDetailNotifierProvider.family(wordId)`)**:
  - Loads full entry details (including revisions and conversational history).
  - Handles editing personal definition with optimistic UI updates.
  - Handles entry deletion and cache cleanup.

### 2.4 Presentation Layer (`client/lib/features/library/presentation/`)
- **`LibraryScreen`**:
  - Search input with clear button and debounced query execution.
  - Scrollable horizontal `FilterChip` bar.
  - `ListView.separated` of `VocabCard` widgets:
    - Headword, part of speech badge, phonetics.
    - Side-by-side or stacked preview of Official vs. Personal definitions.
    - Understanding status badge (`ok` in Emerald, `needs_review` in Amber).
    - Retention badge (interval days).
  - Empty search / empty library state with quick action to capture a new word.
- **`WordDetailScreen`**:
  - Header with headword, audio/phonetic pronunciation, part-of-speech badge, and understanding badge.
  - **Official Dictionary Definition Card** (Slate theme, book icon, canonical snapshot).
  - **Personal Understanding Card** (Indigo/Accent theme, user/brain icon, inline edit button).
  - **Example & Contextual Notes Card**.
  - **Spaced Repetition Stats Card** (Interval, Ease Factor, Repetitions, Due Date).
  - **Collapsible Socratic Transcript Accordion** (reviewing the exact dialogue turns that birthed the word).
  - **Audit Revisions History** (timestamped log of previous user edits).
  - Delete Entry confirmation modal.

---

## 3. Testing & Verification Strategy

1. **Local SQLite DAO Unit Tests (`test/core/database/vocab_entry_dao_test.dart`)**:
   - Test SQLite batch upsert and read.
   - Test full-text SQL filtering (`LIKE %q%`).
   - Test understanding flag and part-of-speech filtering.
2. **LibraryNotifier Unit Tests (`test/features/library/library_notifier_test.dart`)**:
   - Cache-aside initialization (emits local cache first, updates on remote success).
   - Offline resilience (network failure leaves cache intact without throwing).
   - Search filtering and debounce behavior.
3. **WordDetailNotifier Unit Tests (`test/features/library/word_detail_notifier_test.dart`)**:
   - Detail loading with history and revisions.
   - In-place personal definition update with revision bump.
   - Deletion removes from both remote and local SQLite.

---

## 4. Full-Stack Living Documentation Gate

In accordance with `/learn` workspace rules:
- **Guide:** `client/docs/library/library_and_offline_cache.md`
- **Diagram:** `client/docs/diagrams/client_library_flow.svg`

---

## User Confirmation Request
Please review and approve this implementation plan for Step 4. Once approved, implementation will proceed systematically.
