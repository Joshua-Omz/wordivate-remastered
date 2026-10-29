# Subject-Matter Guide: Word Capture, Lexical Lookup, & Session Initiation

## 1. Concept & Systems 'Why'

### 1.1 The Two-Interaction Friction Budget (SRS Section 2.1)
Language learners encounter unfamiliar words while reading articles, books, or technical documentation. If an application requires heavy manual data entry—copying definitions, selecting multiple tags, and navigating through deep menus—the learner's flow is broken and the capture habit is abandoned.

**Wordivate Architectural Principle:** Word capture must require $\le 2$ interactions:
1. **Interaction 1:** Enter the headword (with optional context note).
2. **Interaction 2:** Tap **"Begin Socratic Clarification"**.

### 1.2 Debounced Lexical Previews vs. Dictionary Drift
To provide an authoritative grounding without third-party dictionary hallucinations:
- As the learner types, the client debounces input by 400ms (`_debounceTimer`).
- Once $\ge 2$ characters are entered, `GET /v1/words/lookup?word=...` is queried.
- The server captures or returns an immutable **SHA-256 Definition Snapshot** (`definition_snapshots`), providing phonetic guides, parts of speech, and numbered senses.
- The client renders a live preview card so the user can verify the spelling and sense nuance before the Socratic conversation begins.

### 1.3 Active Session Idempotency & Resumption
PostgreSQL enforces a partial unique constraint `one_active_session_per_word` on `learning_sessions`:
```sql
CREATE UNIQUE INDEX one_active_session_per_word
ON learning_sessions (user_id, headword_key)
WHERE status = 'active';
```
If a learner captures a word that already has an ongoing, active session:
- The backend does not error; it returns the existing session with `is_resumed: true` (HTTP 200).
- The client seamlessly navigates into `/session/:id`, restoring prior turns and drafts without duplicate records or lost work.

---

## 2. Technical Deep-Dive

### 2.1 Domain Models & Clean Data Mapping
All models are immutable and map from Go backend JSON payloads:
```dart
class SenseItem {
  final String senseKey;
  final String partOfSpeech;
  final String definition;
  final String? example;
  final List<String> synonyms;
  ...
}

class LookupResult {
  final String wordText;
  final String headwordKey;
  final String? phonetic;
  final String snapshotId;
  final String source;
  final List<SenseItem> senses;
  ...
}

class StartSessionResult {
  final String sessionId;
  final String wordText;
  final String headwordKey;
  final String status;
  final String snapshotId;
  final bool isResumed;
  final List<ExistingEntrySummary> existingEntries;
  final String promptVersion;
  ...
}
```

### 2.2 The Sealed `CaptureState` State Machine
The capture workflow transitions through explicit sealed states:
```dart
sealed class CaptureState { const CaptureState(); }

class CaptureInitial extends CaptureState { ... }
class CaptureSearching extends CaptureState { final String query; ... }
class CaptureLoaded extends CaptureState { final LookupResult result; final SenseItem? selectedSense; ... }
class CaptureStarting extends CaptureState { ... }
class CaptureSuccess extends CaptureState { final StartSessionResult result; ... }
class CaptureFailure extends CaptureState { final String message; final bool isNotFound; ... }
```

### 2.3 Repository Provider & StateNotifier
The `CaptureNotifier` coordinates lookup queries, sense selection, and session startup while preserving state across rebuilds:
```dart
class CaptureNotifier extends StateNotifier<CaptureState> {
  final CaptureRepository _repository;
  ...
  Future<void> lookup(String word) async { ... }
  void selectSense(SenseItem sense) { ... }
  Future<StartSessionResult?> startSession({required String wordText, String? contextNote}) async { ... }
  void reset() { ... }
}
```

---

## 3. Architecture & Visual Flow

![Wordivate Client Capture & Lexical Lookup Flow](../diagrams/client_capture_flow.svg)

### Step-by-Step Architectural Walkthrough:

1. **User Enters Headword:**
   - Learner opens `CaptureModal` from the Home screen banner or bottom navigation FAB (`+`).
   - Typing into `WordTextField` triggers `_onWordChanged` with a 400ms debounce timer.
2. **Asynchronous Lookup Request:**
   - When the timer fires, `CaptureNotifier.lookup` emits `CaptureSearching(word)`.
   - `CaptureRepositoryImpl` dispatches `GET /v1/words/lookup?word=...` via `Dio`.
   - `AuthInterceptor` injects the verified JWT Bearer token into the request header.
3. **Backend Lexical Grounding:**
   - Go backend normalizes the term, verifies length constraints, queries the dictionary client with a 5s timeout, and stores/retrieves an immutable SHA-256 snapshot.
4. **Lexical Preview Rendered:**
   - On success, `CaptureNotifier` emits `CaptureLoaded(result)`.
   - `CaptureModal` displays phonetic text (e.g. `/ɪˈfɛm.ər.əl/`), part-of-speech badge (`ADJECTIVE`), and definition text.
   - If multiple senses are returned, horizontal choice chips allow the learner to select their target nuance.
5. **Session Initiation / Resumption:**
   - Learner taps **"Begin Socratic Clarification"** (Interaction 2).
   - `CaptureNotifier` emits `CaptureStarting()` and posts `POST /v1/sessions` with `word_text`, `context_note`, and `selected_sense_key`.
   - If an active session exists, the backend returns `is_resumed: true`; otherwise a fresh session is spawned (`is_resumed: false`).
6. **Navigation to Socratic Dialogue:**
   - `CaptureModal` closes via `context.pop()`.
   - App navigates to `/session/:id` via `context.push(RouteNames.sessionPath(result.sessionId))`.

---

## 4. Verification & Testing

### 4.1 Running the Automated Test Suite
Execute the Flutter test suite covering the capture notifier and shell integration:
```bash
cd client
flutter test test/features/capture/capture_notifier_test.dart
```

*Expected Output:*
```text
CaptureNotifier Unit Tests initializes with CaptureInitial [PASS]
CaptureNotifier Unit Tests lookup transitions to CaptureSearching then CaptureLoaded upon success [PASS]
CaptureNotifier Unit Tests lookup transitions to CaptureFailure with isNotFound=true on 404 [PASS]
CaptureNotifier Unit Tests lookup transitions to CaptureFailure on general network failure [PASS]
CaptureNotifier Unit Tests selectSense updates selectedSense when state is CaptureLoaded [PASS]
CaptureNotifier Unit Tests startSession dispatches selected sense and transitions to CaptureSuccess [PASS]
CaptureNotifier Unit Tests startSession transitions to CaptureFailure on server error [PASS]
CaptureNotifier Unit Tests reset restores state to CaptureInitial [PASS]
All tests passed!
```

### 4.2 Manual Device / Simulator Verification

1. **Open Capture Modal:**
   - On `HomeScreen`, tap **"Capture New Word"** or the bottom FAB (`+`).
   - Verify modal opens smoothly with auto-focus on the headword field.
2. **Debounced Lookup Verification:**
   - Type `"ephemeral"`.
   - Observe the subtle spinner and notice: *"Looking up authoritative dictionary snapshot..."*.
   - Verify the lexical preview card appears displaying:
     - Headword `"ephemeral"`
     - Phonetic `"/ɪˈfɛm.ər.əl/"`
     - Part of speech chip `ADJECTIVE`
     - Definition: *"Lasting for a very short time."*
3. **Multi-Sense Selection:**
   - If multiple senses exist (e.g., Adjective vs. Noun), tap between the sense chips.
   - Verify the definition card immediately switches to reflect the selected sense nuance.
4. **Context Input & Socratic Start:**
   - In "Encountered Context", type: `"The team took emergency measures to mitigate the damage."`
   - Tap **"Begin Socratic Clarification"**.
   - Verify the button shows a loading spinner, the modal closes, and the app transitions into the Socratic chat screen for that session.
