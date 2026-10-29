# Wordivate Client: Frontend Architecture Proposal

This document outlines the architectural blueprint, package selections, state management topology, local storage design, and networking layer for the Wordivate Flutter mobile application (`client/`).

---

## 1. System Philosophy & Engineering Objectives

The Wordivate mobile client is designed around three architectural pillars:
1. **Low Friction & Instant Responsiveness (NFR-P1):** Opening the app to capture a word must render in under 1.0 second. Network operations must never block the UI thread.
2. **Offline-Resilient Availability:** Mobile network connections fluctuate. Learners must be able to view their committed library, study due words, and draft Socratic responses completely offline.
3. **Clean Feature-First Modularity (NFR-M1):** Code is organized strictly by business capability rather than technical role, avoiding monolithic cross-dependencies.

*Think of the architecture like a field researcher's expedition setup:*
> The mobile client carries its own field notebook (local SQLite database) in its backpack. It can read past notes, jot down new observations, and practice flashcards without any cellular signal. When a network satellite link (Dio HTTP/SSE) connects, the field notebook synchronizes bidirectionally with the central research institute (Go backend server).

---

## 2. Technology Stack & Key Dependencies

| Domain | Selected Package | Architectural Role & Rationale |
| :--- | :--- | :--- |
| **State & Session Management** | `flutter_riverpod: ^2.5.1` | Compile-time safe, testable dependency injection and reactive state management without BuildContext limitations. |
| **Declarative Routing** | `go_router: ^14.2.0` | URL-based routing, deep-linking, auth redirect guards, and `ShellRoute` for persistent bottom navigation. |
| **Networking & API** | `dio: ^5.4.3+1` | Production-grade HTTP client with interceptor pipelines, request timeouts, structured error handling, and stream responses. |
| **Local Offline Storage** | `sqflite: ^2.3.3+1` + `path` | Relational SQLite database for offline library access, search indexing, and draft message buffering. |
| **Secure Key Storage** | `flutter_secure_storage: ^9.2.2` | Encrypted platform storage (Keychain on iOS, Keystore/EncryptedSharedPreferences on Android) for JWT tokens. |
| **Typography & Fonts** | `google_fonts: ^6.2.1` | Native runtime font caching for **Inter**, conforming to the UI Visual System. |

---

## 3. Directory Layout (Feature-First Architecture)

```
client/lib/
├── core/
│   ├── database/               # Local SQLite database service, migrations, and DAOs
│   │   ├── app_database.dart
│   │   ├── tables.dart
│   │   └── dao/
│   ├── network/                # HTTP client, interceptors, and endpoints
│   │   ├── api_client.dart     # Configured Dio instance
│   │   ├── endpoints.dart      # Static URL route constants
│   │   ├── failure.dart        # Unified domain failure hierarchy
│   │   └── interceptors/       # Auth token injection, logging, error mapping
│   ├── router/                 # GoRouter declaration, routes, and auth redirect guards
│   │   ├── app_router.dart
│   │   └── route_names.dart
│   ├── theme/                  # Design tokens from UI Visual System
│   │   ├── app_colors.dart
│   │   ├── app_typography.dart
│   │   └── app_theme.dart
│   └── widgets/                # Atomic UI building blocks (buttons, inputs, cards)
│       ├── word_button.dart
│       ├── word_text_field.dart
│       └── status_badge.dart
│
├── features/
│   ├── auth/                   # Authentication & Credentials
│   │   ├── data/               # AuthRepository (Dio API + SecureStorage)
│   │   ├── domain/             # User, AuthToken, AuthState models
│   │   └── presentation/       # LoginScreen, RegisterScreen, auth providers
│   ├── capture/                # Word Capture & Lexical Lookup
│   │   ├── data/               # CaptureRepository (lookup & session start)
│   │   ├── domain/             # WordLookupResult, SocraticDraftSession models
│   │   └── presentation/       # CaptureModal/Screen, lookup state notifier
│   ├── socratic_session/       # Real-time Socratic Chat & Commit Flow
│   │   ├── data/               # SocraticRepository (SSE streaming, draft commit)
│   │   ├── domain/             # Session, Message, CommitDraft models
│   │   └── presentation/       # SocraticChatScreen, chat streaming notifier, commit dialog
│   ├── library/                # Vocabulary Library & Search
│   │   ├── data/               # LibraryRepository (local SQLite + remote sync)
│   │   ├── domain/             # VocabEntry, EntryRevision, LibraryFilter models
│   │   └── presentation/       # LibraryScreen, WordDetailScreen, search notifier
│   └── adaptive_recall/        # Spaced Repetition (SRS) Retention Engine
│       ├── data/               # RecallRepository (due words & review submissions)
│       ├── domain/             # DueWordItem, ReviewSubmission, RecallSchedule models
│       └── presentation/       # RecallScreen, flashcard evaluation notifier
│
└── main.dart                   # Application entry point with ProviderScope
```

---

## 4. Layered System Architecture

```
+-------------------------------------------------------------------------------+
|                           PRESENTATION LAYER (UI)                             |
|  - Screens (CaptureScreen, ChatScreen, LibraryScreen, RecallScreen)           |
|  - Atomic Widgets (WordCard, DefinitionCompare, ChatBubble, StatusBadge)      |
|  - Riverpod Notifiers (AsyncNotifier<T>, StateNotifier<T>)                   |
+---------------------------------------+---------------------------------------+
                                        | Dispatches actions / listens to state
                                        v
+-------------------------------------------------------------------------------+
|                            APPLICATION / DOMAIN LAYER                         |
|  - Immutable Domain Models (User, Session, Message, VocabEntry, DueWord)     |
|  - Domain Failures (NetworkFailure, AuthFailure, ValidationFailure)           |
|  - Business Logic & Local Draft Validators                                    |
+---------------------------------------+---------------------------------------+
                                        | Calls repository contracts
                                        v
+-------------------------------------------------------------------------------+
|                              DATA REPOSITORY LAYER                            |
|                 WordivateRepository (Abstract Contract & Impl)                |
|           +---------------------------+---------------------------+           |
|           |                                                       |           |
|           v                                                       v           |
|    REMOTE DATA SOURCE (Dio)                       LOCAL DATA SOURCE (SQLite)  |
|  - Endpoints Layer                                - SQLite Tables             |
|  - AuthInterceptor (JWT injection)                - Offline Cache             |
|  - SSE Event Stream Reader                        - Draft Buffering           |
|  - 401 Token Refresh Pipeline                     - Immediate List Reads      |
+-------------------------------------------------------------------------------+
```

---

## 5. Subsystem Deep-Dives

### 5.1 Networking & Endpoints Layer (`core/network/`)
The network layer encapsulates all communication with the Go backend server using **Dio**:

1. **Centralized Endpoints (`endpoints.dart`):**
   ```dart
   class Endpoints {
     static const String baseUrl = 'http://10.0.2.2:8080/v1'; // Android emulator localhost
     
     // Auth
     static const String login = '/auth/login';
     static const String register = '/auth/register';
     
     // Capture & Lexical
     static const String lookup = '/words/lookup';
     static const String sessions = '/sessions';
     
     // Socratic Chat & SSE
     static String sessionDetail(String id) => '/sessions/$id';
     static String sessionMessages(String id) => '/sessions/$id/messages';
     static String sessionAbandon(String id) => '/sessions/$id/abandon';
     static String sessionResume(String id) => '/sessions/$id/resume';
     
     // Commit & Library
     static String commitDraft(String id) => '/sessions/$id/commit-draft';
     static String commit(String id) => '/sessions/$id/commit';
     static const String words = '/words';
     static String wordDetail(String id) => '/words/$id';
     
     // Adaptive Recall (SRS)
     static const String recallDue = '/recall/due';
     static const String recallReviews = '/recall/reviews';
   }
   ```

2. **Interceptor Pipeline:**
   - **`AuthInterceptor`:** Intercepts outgoing requests, reads JWT from `flutter_secure_storage`, and attaches `Authorization: Bearer <token>`. Handles HTTP 401 by clearing session and redirecting to login.
   - **`IdempotencyInterceptor`:** Automatically generates and attaches a unique UUID v4 `Idempotency-Key` header to mutating commit requests (`POST /commit`).
   - **`LoggingInterceptor`:** Structured console logging in debug mode.

3. **Server-Sent Events (SSE) Streaming:**
   - For `POST /v1/sessions/{id}/messages`, Dio requests `ResponseType.stream`.
   - The repository parses `event: token\ndata: {"token":"..."}\n\n` frames and emits individual string tokens to a Dart `Stream<String>`.

---

### 5.2 Local Availability & Offline SQLite Persistence (`core/database/`)
To satisfy **NFR-R1** and ensure zero data loss during cellular drops, the local SQLite database maintains four tables:

1. **`cached_vocab_entries`:** Mirrored copy of committed library items for instant offline search and reading.
2. **`cached_due_words`:** Mirrored list of due words allowing the learner to review flashcards on flights or subways.
3. **`pending_reviews`:** Review ratings submitted offline, queued to synchronize via `POST /recall/reviews` once online.
4. **`unsent_message_drafts`:** If the connection drops during a Socratic turn, user draft text is saved locally and presented upon reopening the app.

---

### 5.3 State Management & Session Control (`flutter_riverpod`)

State is organized into granular, single-responsibility Riverpod providers:

1. **`authNotifierProvider` (`AsyncNotifier<AuthState>`):**
   - Tracks `Authenticated(User, token)`, `Unauthenticated`, or `Loading`.
   - Listens to token expiration and notifies `GoRouter` for redirection.
2. **`socraticSessionNotifierProvider` (`FamilyAsyncNotifier<SessionState, String>`):**
   - Manages interactive dialogue state for a specific session ID.
   - Accumulates streaming tokens into the active assistant bubble.
   - Tracks session lifecycle: `active`, `streaming`, `committing`, `committed`, `abandoned`.
3. **`libraryNotifierProvider` (`AsyncNotifier<List<VocabEntry>>`):**
   - Manages search query debounce (300ms) and filter chips (`All | Learning | Committed`).
   - Reads instantly from local SQLite cache, then refreshes from `GET /v1/words` in the background.
4. **`recallNotifierProvider` (`AsyncNotifier<List<DueWordItem>>`):**
   - Holds due words queue. On score submission (0–5), optimistically advances the card stack and submits the review.

---

### 5.4 Routing & Navigation Graph (`core/router/`)

The routing layer uses **`go_router`** with a `StatefulShellRoute` to maintain independent navigation stacks across bottom tabs:

```
/ (Redirects to /home if authenticated, /login if unauthenticated)
├── /login
├── /register
└── ShellRoute (Persistent Bottom Navigation Bar)
    ├── /home (Tab 1: Capture Entry & Quick Search)
    │   └── /capture-dialog
    ├── /library (Tab 2: Filterable Word Collection)
    │   └── /words/:id (Word Detail View with Side-by-Side Definitions)
    ├── /recall (Tab 3: Spaced Repetition Due Queue)
    └── /profile (Tab 4: Settings, Retention Stats, Export)

Full-Screen Modal Routes:
└── /session/:id (Active Socratic Chat Screen with Header Target Word)
```

---

## 6. Drawbacks & Trade-offs

| Design Decision | Approach Chosen | Trade-offs & Alternatives |
| :--- | :--- | :--- |
| **Local Persistence Engine** | Relational `sqflite` (SQLite) | **Alternative:** Simple Key-Value (`shared_preferences`, `hive`).<br>**Trade-off:** SQLite requires table schemas and SQL migrations, but enables relational multi-column full-text querying, proper foreign keys, and atomic batch sync. |
| **HTTP Transport** | `dio` with custom interceptors | **Alternative:** Dart standard `http` package.<br>**Trade-off:** `dio` adds ~250KB to the app binary, but provides built-in interceptors, stream cancellation, and timeout management that would otherwise require hundreds of lines of fragile boilerplate. |
| **Routing Strategy** | `go_router` with `StatefulShellRoute` | **Alternative:** Vanilla Navigator 2.0 / `MaterialApp(routes)`.<br>**Trade-off:** GoRouter has a slight learning curve, but eliminates state loss when switching between bottom navigation tabs and provides declarative URL-driven route guards. |
| **State Management** | `flutter_riverpod` 2.x | **Alternative:** `flutter_bloc` / `Provider`.<br>**Trade-off:** Riverpod requires wrapping the root in `ProviderScope`, but guarantees compile-time provider safety, zero BuildContext dependency in business logic, and effortless unit test mocking. |

---

## 7. Next Engineering Steps

1. **Dependency Installation:** Update [`client/pubspec.yaml`](./client/pubspec.yaml) with `flutter_riverpod`, `go_router`, `dio`, `sqflite`, `flutter_secure_storage`, and `google_fonts`.
2. **Core Foundation Setup:**
   - Implement `core/theme/` (colors and Inter typography scale from the UI Visual System).
   - Implement `core/network/` (`api_client.dart` and `endpoints.dart`).
   - Implement `core/database/` (`app_database.dart` with SQLite schema).
   - Implement `core/router/` (`app_router.dart` with bottom navigation shell).
3. **Feature Implementation Sequence:**
   - **Step 1:** Auth feature (Login, Register, Token persistence).
   - **Step 2:** Capture feature (Word capture input, dictionary lookup).
   - **Step 3:** Socratic Chat feature (SSE token streaming, message sequencing, commit dialog).
   - **Step 4:** Library feature (Offline SQLite cache, full-text search, side-by-side definitions).
   - **Step 5:** Adaptive Recall feature (SM-2 due cards evaluation).
