# Subject-Matter Guide: Socratic Chat, SSE Token Streaming, & Commit Synthesis

## 1. Concept & Systems 'Why'

### 1.1 Unidirectional Streaming: Why Server-Sent Events (SSE)?
Large Language Model (LLM) inference generates output incrementally, token by token. In a conversational vocabulary acquisition tool like Wordivate, waiting for the full response (often 3 to 8 seconds) before displaying any text degrades user engagement and perceived performance.

To stream tokens to the client in real time, systems architectures generally evaluate three patterns:
1. **Short / Long Polling:** High HTTP handshake overhead, battery drain, and arbitrary latency gaps.
2. **WebSockets (`ws://` / `wss://`):** Full-duplex bidirectional TCP channels. Requires protocol switching (`101 Switching Protocols`), stateful load-balancer sticky sessions, custom heartbeat/ping-pong frames, and often fails behind corporate proxies or mobile carrier NATs.
3. **Server-Sent Events (SSE) (`text/event-stream`):** Standard unidirectional HTTP streaming over HTTP/1.1 or HTTP/2. The client sends a standard HTTP POST request with user input, and the server keeps the response body open, writing chunks formatted as plain text event frames.

> **Real-World Analogy:**  
> Think of it like a **financial news ticker tape machine**. When you want the latest stock market news, you do not need an open two-way telephone call (a WebSocket) where both parties must maintain constant voice contact and protocol negotiation. Instead, you send a single query to the dispatch room, and the ticker tape begins spooling printed paper into your office one line at a time (Server-Sent Events). The communication is unidirectional, lightweight, and uses standard office cables.

```mermaid
sequenceDiagram
    autonumber
    actor Learner as Learner (Flutter UI)
    participant Notifier as SocraticSessionNotifier
    participant Repo as SocraticRepository (Dio)
    participant Server as Go Socratic Engine

    Learner->>Notifier: sendMessage("I would take defensive measures.")
    Notifier->>Notifier: Optimistic insert (userSeq) & set isStreaming=true
    Notifier->>Repo: sendMessageStream(sessionId, content)
    Repo->>Server: POST /v1/sessions/:id/messages (Accept: text/event-stream)
    
    loop Token Generation
        Server-->>Repo: event: token\ndata: {"type":"token","token":"..."}\n\n
        Repo-->>Notifier: yield StreamTokenEvent(token: "...")
        Notifier->>Notifier: Accumulate in StringBuffer & update streamingText
        Notifier-->>Learner: Re-render typing bubble with latest text
    end

    Server-->>Repo: event: done\ndata: {"type":"done","seq":3,"token_count":42}\n\n
    Repo-->>Notifier: yield StreamTokenEvent(isDone: true)
    Notifier->>Notifier: Finalize assistant message (seq=3) & clear stream buffer
    Notifier-->>Learner: Display finalized Assistant Message Card
```

### 1.2 Monotonic Sequencing (`seq`) vs. UI Race Conditions
Mobile networks are prone to jitter, packet reordering, and intermittent drops. In a multi-turn Socratic dialogue, message ordering cannot depend on client-side timestamps or receipt order.

PostgreSQL models each session's conversation turns using a strictly increasing integer sequence:
```sql
CREATE TABLE session_messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    session_id UUID NOT NULL REFERENCES learning_sessions(id) ON DELETE CASCADE,
    seq INT NOT NULL,
    role VARCHAR(16) NOT NULL, -- 'user' or 'assistant'
    content TEXT NOT NULL,
    token_count INT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_session_seq UNIQUE (session_id, seq)
);
```

> **Real-World Analogy:**  
> Think of it like **numbered pages in a court reporter's transcript**. No matter what order witness notes are gathered or transmitted across the wire, page 4 always comes after page 3. If an assistant's streamed turn arrives with `seq: 2`, the UI inserts it into its exact ledger position regardless of device clock drift.

### 1.3 Strict Separation: Personal Definition vs. Official Snapshot
Wordivate enforces an architectural and cognitive separation between two distinct definitions:
1. **The Official Definition:** Immutable lexical truth from the SHA-256 dictionary snapshot (`definition_snapshots`), providing standard phonetics, parts of speech, and canonical senses.
2. **The Personal Definition:** The learner's own synthesized mental model, extracted *exclusively* from their reflections during the dialogue. The AI is strictly barred from hallucinating phrases the user never said.

---

## 2. Technical Deep-Dive

### 2.1 W3C Event Stream Framing & TCP Line Splitting
Under the W3C Server-Sent Events standard, streams are sent with Content-Type `text/event-stream` and structured as:
```text
event: token
data: {"type":"token","token":"It ","seq":2}

event: token
data: {"type":"token","token":"means "}

event: done
data: {"type":"done","done":true,"seq":2,"token_count":34}

```

Because TCP operates on byte streams, packets can fragment mid-line or bundle multiple frames together. In [socratic_repository.dart](file:///c:/Users/joshu/OneDrive/Documents/300level%20folder/other%20stuff/projects/wordivate/Wordivate-Remastered/client/lib/features/socratic_session/data/socratic_repository.dart), we pipe the raw byte stream through Dart's built-in `utf8.decoder` and `const LineSplitter()`:

```dart
// client/lib/features/socratic_session/data/socratic_repository.dart
@override
Stream<StreamTokenEvent> sendMessageStream(String sessionId, String content) async* {
  final response = await _dio.post<ResponseBody>(
    Endpoints.sessionMessages(sessionId),
    data: {'content': content.trim()},
    options: Options(
      responseType: ResponseType.stream,
      headers: {
        'Accept': 'text/event-stream',
        'Cache-Control': 'no-cache',
      },
    ),
  );

  final linesStream = utf8.decoder
      .bind(response.data!.stream)
      .transform(const LineSplitter());

  String currentEvent = 'token';

  await for (final line in linesStream) {
    if (line.startsWith('event:')) {
      currentEvent = line.substring(6).trim();
    } else if (line.startsWith('data:')) {
      final dataString = line.substring(5).trim();
      if (dataString.isNotEmpty) {
        final jsonMap = jsonDecode(dataString) as Map<String, dynamic>;
        final event = StreamTokenEvent.fromJson(jsonMap);
        yield event;

        if (event.isDone || currentEvent == 'done') {
          return;
        }
      }
    }
  }
}
```

### 2.2 Riverpod StateNotifier & Token Accumulation
State updates during real-time streaming must remain atomic and responsive. In [socratic_notifier.dart](file:///c:/Users/joshu/OneDrive/Documents/300level%20folder/other%20stuff/projects/wordivate/Wordivate-Remastered/client/lib/features/socratic_session/application/socratic_notifier.dart):
1. **Optimistic Insert:** The user's input is immediately added to `messages` as a provisional turn (`temp-user-$userSeq`).
2. **Buffer Accumulation:** As SSE tokens arrive, they append to a local `StringBuffer`. The state is updated with `streamingText: buffer.toString()`, causing only the active streaming bubble to redraw.
3. **Stream Finalization:** When the `done` event is received, the accumulated text is promoted into a permanent `SocraticMessage` with its authoritative `seq` and `tokenCount`, and `isStreaming` is reset to `false`.

```dart
// client/lib/features/socratic_session/application/socratic_notifier.dart
_streamSubscription = stream.listen(
  (event) {
    if (event.isToken && event.token != null) {
      buffer.write(event.token);
      state = (state as SocraticActive).copyWith(
        streamingText: buffer.toString(),
      );
    } else if (event.isDone) {
      final finalizedMessages = List<SocraticMessage>.from((state as SocraticActive).messages);
      finalizedMessages.add(
        SocraticMessage(
          id: 'assistant-$assistantSeq',
          sessionId: sessionId,
          seq: event.seq ?? assistantSeq,
          role: 'assistant',
          content: buffer.toString(),
          tokenCount: event.tokenCount,
          createdAt: DateTime.now(),
        ),
      );
      state = (state as SocraticActive).copyWith(
        messages: finalizedMessages,
        isStreaming: false,
        clearStreamingText: true,
      );
      completer.complete();
    }
  },
  onError: (err) { ... },
  onDone: () { ... },
  cancelOnError: true,
);
```

### 2.3 The Atomic Commit Transaction
When the conversation reaches sufficient clarity:
1. Learner or AI triggers **Commit Review**.
2. Client queries `POST /v1/sessions/:id/commit-draft` to obtain the AI's comprehension verdict (`sufficient` / `needs_review`) and candidate definition.
3. [CommitDialog](file:///c:/Users/joshu/OneDrive/Documents/300level%20folder/other%20stuff/projects/wordivate/Wordivate-Remastered/client/lib/features/socratic_session/presentation/widgets/commit_dialog.dart) presents a side-by-side comparison:
   - **Left / Top:** Immutable Official Snapshot (`officialDefinition`).
   - **Right / Bottom:** Editable Candidate Personal Definition.
4. On tap **"Commit to My Library"**, the client sends `POST /v1/sessions/:id/commit` with an `Idempotency-Key` header (generated automatically by [IdempotencyInterceptor](file:///c:/Users/joshu/OneDrive/Documents/300level%20folder/other%20stuff/projects/wordivate/Wordivate-Remastered/client/lib/core/network/api_client.dart)).
5. The session transitions to `committed`, the word entry is saved, and the user is navigated into their Library.

---

## 3. Architecture & Visual Flow

![Wordivate Client Socratic Chat & SSE Streaming Flow](../diagrams/client_socratic_flow.svg)

### Step-by-Step Architectural Walkthrough:

1. **Screen Mount & Rehydration:**
   - Navigating to `/session/:id` triggers Riverpod family provider `socraticSessionNotifierProvider(sessionId)`.
   - `SocraticSessionNotifier` starts in `SocraticLoading()` and requests `GET /v1/sessions/:id`.
   - The returned message array is sorted by `seq` ascending, transitioning the UI to `SocraticActive`.
2. **User Reflection Turn:**
   - User types their conceptual interpretation into `TextField` and taps Send.
   - The UI optimistically adds the user's message to the chat list, autoscrolls to the bottom, and sets `isStreaming: true`.
3. **HTTP Streaming Connection:**
   - `SocraticRepositoryImpl` issues `POST /v1/sessions/:id/messages` with `ResponseType.stream`.
   - The Go backend flushes HTTP chunks as Gemini generates tokens.
4. **Token Accumulation:**
   - Incoming bytes pass through `utf8.decoder` and `LineSplitter`.
   - `StreamTokenEvent` instances update the live assistant bubble.
5. **Terminal Frame & Finalization:**
   - Server emits `event: done` with the final sequence number and token count.
   - The buffer converts into a finalized `SocraticMessage`, completing the turn.
6. **Commit & Navigation:**
   - User taps the green **Commit** button in the top AppBar.
   - `CommitDialog` displays comprehension status and candidate definition.
   - Upon confirmation, `commitSession()` commits the entry to SQLite/PostgreSQL, transitioning state to `SocraticCommitted`.

---

## 4. Drawbacks & Trade-offs

| Design Decision | Approach Used | Drawbacks & Trade-offs | Mitigations & Alternatives |
| :--- | :--- | :--- | :--- |
| **Transport Protocol** | **Server-Sent Events (SSE)** over HTTP POST | SSE is unidirectional; the client cannot send message replies over the same socket connection. | For LLM chat, conversational turns are naturally request-response. Sending replies as new POST requests simplifies proxy caching and error boundaries without WebSocket connection state complexity. |
| **Stream Parsing** | **`LineSplitter()`** stream transformation | Each new line emits an event to the Dart event loop, adding microtask overhead for very high-frequency streams. | LLM tokens arrive at human-readable rates (20–60 tokens/sec), well within Flutter's 60/120fps budget. `StringBuffer` avoids quadratic string reallocation. |
| **UI Updates** | **`copyWith(streamingText)`** per token | Triggers widget rebuild on each token chunk. | In `SocraticChatScreen`, message history is cached in a `ListView.builder` where only the trailing active bubble rebuilds when `streamingText` changes. |
| **Optimistic Turns** | **Provisional `temp-user-$seq`** | If the network fails before the server receives the turn, an orphaned provisional turn could remain. | Wrapped in `try/catch/onError`: if the stream throws immediately, the notifier rolls back the optimistic turn and displays an error SnackBar. |

---

## 5. Ground Truth & References

- **Official W3C SSE Specification:** [W3C Server-Sent Events](https://html.spec.whatwg.org/multipage/server-sent-events.html)
- **MDN Web Docs:** [Using Server-Sent Events](https://developer.mozilla.org/en-US/docs/Web/API/Server-sent_events/Using_server-sent_events)
- **Dart Language Documentation:** [Streams in Dart](https://dart.dev/tutorials/language/streams) & [LineSplitter Class](https://api.dart.dev/stable/dart-convert/LineSplitter-class.html)
- **Riverpod Architecture Standards:** [Riverpod StateNotifierProvider](https://riverpod.dev/docs/providers/state_notifier_provider)
- **Dio HTTP Streaming:** [Dio ResponseType.stream](https://pub.dev/packages/dio#streaming)

---

## 6. Verification & Testing

### 6.1 Running the Automated Test Suite
Execute the Flutter test suite covering the Socratic session notifier and streaming flow:
```bash
cd client
flutter test test/features/socratic_session/socratic_session_notifier_test.dart
```

*Expected Output:*
```text
SocraticSessionNotifier Unit Tests initializes with SocraticLoading then transitions to SocraticActive with history [PASS]
SocraticSessionNotifier Unit Tests loadSession transitions to SocraticError on network failure [PASS]
SocraticSessionNotifier Unit Tests sendMessage optimistically appends user turn and accumulates SSE streaming tokens [PASS]
SocraticSessionNotifier Unit Tests getCommitDraft fetches AI synthesis draft [PASS]
SocraticSessionNotifier Unit Tests commitSession commits personal definition and transitions to SocraticCommitted [PASS]
SocraticSessionNotifier Unit Tests abandonSession updates session status to abandoned [PASS]
All tests passed!
```

### 6.2 Manual Device / Simulator Verification

1. **Enter Socratic Session:**
   - From Capture modal, type a term (e.g., `"mitigate"`) and tap **"Begin Socratic Clarification"**.
   - Verify screen transitions to `SocraticChatScreen` with headword title, status badge (`Active`), and top actions.
2. **Observe Historical Transcript:**
   - Verify previous conversation turns (or initial AI prompt) appear with proper avatar indicators (bot vs user).
3. **Send Message & Token Streaming:**
   - Type `"It means to soften or reduce the harshness of a problem."` and tap Send.
   - Verify:
     - User bubble appears immediately (optimistic turn).
     - Streaming bubble appears below with animated typing indicator.
     - Tokens stream in real time without screen jitter.
     - Input field disables during streaming.
4. **Commit Dialog & Library Storage:**
   - Tap the checkmark icon (**Commit**) in the top app bar.
   - Verify `CommitDialog` opens with:
     - AI comprehension badge (`Sufficient`).
     - Official dictionary definition.
     - Candidate personal definition pre-populated in the text field.
   - Edit the personal definition if desired and tap **"Commit to My Library"**.
   - Verify the dialog closes, session state updates to `Committed`, and navigation proceeds to the Library screen.
