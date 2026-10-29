// Purpose: Sealed state machine representing the lifecycle of an interactive Socratic dialogue.
// Architecture: client/lib/features/socratic_session/domain/socratic_state.dart

import 'socratic_models.dart';

/// Sealed representation of Socratic chat session UI and streaming states.
sealed class SocraticSessionState {
  const SocraticSessionState();
}

/// Initial state while rehydrating session metadata and prior message turns.
class SocraticLoading extends SocraticSessionState {
  const SocraticLoading();
}

/// Active conversation supporting user input, message review, and live SSE streaming.
class SocraticActive extends SocraticSessionState {
  final SocraticSession session;
  final List<SocraticMessage> messages;
  final String? streamingText;
  final bool isStreaming;

  const SocraticActive({
    required this.session,
    required this.messages,
    this.streamingText,
    this.isStreaming = false,
  });

  SocraticActive copyWith({
    SocraticSession? session,
    List<SocraticMessage>? messages,
    String? streamingText,
    bool? isStreaming,
    bool clearStreamingText = false,
  }) {
    return SocraticActive(
      session: session ?? this.session,
      messages: messages ?? this.messages,
      streamingText: clearStreamingText ? null : (streamingText ?? this.streamingText),
      isStreaming: isStreaming ?? this.isStreaming,
    );
  }
}

/// AI commit synthesis and personal definition drafting in progress.
class SocraticDraftingCommit extends SocraticSessionState {
  final SocraticSession session;
  final List<SocraticMessage> messages;
  final CommitDraft draft;

  const SocraticDraftingCommit({
    required this.session,
    required this.messages,
    required this.draft,
  });
}

/// Session successfully committed into the personal library.
class SocraticCommitted extends SocraticSessionState {
  final SocraticSession session;
  final CommitResult result;

  const SocraticCommitted({
    required this.session,
    required this.result,
  });
}

/// Failure during session operations or SSE transport.
class SocraticError extends SocraticSessionState {
  final String message;
  final SocraticSession? session;
  final List<SocraticMessage>? messages;

  const SocraticError(
    this.message, {
    this.session,
    this.messages,
  });
}
