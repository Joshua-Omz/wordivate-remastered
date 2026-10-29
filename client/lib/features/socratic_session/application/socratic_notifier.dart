// Purpose: Application StateNotifier managing Socratic conversation turns, SSE token accumulation, and commit workflows.
// Architecture: client/lib/features/socratic_session/application/socratic_notifier.dart

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/failure.dart';
import '../data/socratic_repository.dart';
import '../domain/socratic_models.dart';
import '../domain/socratic_state.dart';

/// Notifier managing Socratic dialogue state, live SSE stream accumulation, and commit dialog interactions.
class SocraticSessionNotifier extends StateNotifier<SocraticSessionState> {
  final String sessionId;
  final SocraticRepository _repository;
  StreamSubscription<StreamTokenEvent>? _streamSubscription;

  SocraticSessionNotifier({
    required this.sessionId,
    required SocraticRepository repository,
  })  : _repository = repository,
        super(const SocraticLoading()) {
    loadSession();
  }

  @override
  void dispose() {
    _streamSubscription?.cancel();
    super.dispose();
  }

  /// Loads the session metadata and historical message transcript from the backend.
  Future<void> loadSession() async {
    state = const SocraticLoading();
    try {
      final result = await _repository.getSession(sessionId);
      state = SocraticActive(
        session: result.session,
        messages: result.messages,
      );
    } on Failure catch (f) {
      state = SocraticError(f.message);
    } catch (e) {
      state = SocraticError(e.toString());
    }
  }

  /// Sends a learner reflection turn and progressively accumulates SSE streaming tokens into the assistant bubble.
  Future<void> sendMessage(String content) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;

    final currentState = state;
    if (currentState is! SocraticActive || currentState.isStreaming) return;

    // Determine monotonic seq numbers
    final currentMessages = List<SocraticMessage>.from(currentState.messages);
    final int userSeq =
        (currentMessages.isNotEmpty ? currentMessages.last.seq : 0) + 1;
    final int assistantSeq = userSeq + 1;

    // Optimistically insert user turn
    final userMessage = SocraticMessage(
      id: 'temp-user-$userSeq',
      sessionId: sessionId,
      seq: userSeq,
      role: 'user',
      content: trimmed,
      createdAt: DateTime.now(),
    );

    currentMessages.add(userMessage);

    // Transition to streaming active state with empty streaming buffer
    state = currentState.copyWith(
      messages: currentMessages,
      isStreaming: true,
      streamingText: '',
      clearStreamingText: false,
    );

    final StringBuffer buffer = StringBuffer();

    try {
      final stream = _repository.sendMessageStream(sessionId, trimmed);
      final completer = Completer<void>();

      _streamSubscription?.cancel();
      _streamSubscription = stream.listen(
        (event) {
          if (event.isToken && event.token != null) {
            buffer.write(event.token);
            final activeState = state;
            if (activeState is SocraticActive) {
              state = activeState.copyWith(
                streamingText: buffer.toString(),
              );
            }
          } else if (event.isDone) {
            // Stream completed; convert streaming buffer into finalized assistant message
            final finalizedMessages =
                List<SocraticMessage>.from((state as SocraticActive).messages);

            final assistantMessage = SocraticMessage(
              id: 'assistant-$assistantSeq',
              sessionId: sessionId,
              seq: event.seq ?? assistantSeq,
              role: 'assistant',
              content: buffer.toString(),
              tokenCount: event.tokenCount,
              createdAt: DateTime.now(),
            );

            finalizedMessages.add(assistantMessage);

            state = (state as SocraticActive).copyWith(
              messages: finalizedMessages,
              isStreaming: false,
              clearStreamingText: true,
            );

            if (!completer.isCompleted) completer.complete();
          }
        },
        onError: (err) {
          final errorMsg = err is Failure ? err.message : err.toString();
          final activeState = state;
          if (activeState is SocraticActive) {
            state = activeState.copyWith(isStreaming: false);
          }
          if (!completer.isCompleted) completer.completeError(errorMsg);
        },
        onDone: () {
          if (!completer.isCompleted) {
            // Safety fallback if 'done' event was omitted on EOF
            final activeState = state;
            if (activeState is SocraticActive && activeState.isStreaming) {
              final finalizedMessages =
                  List<SocraticMessage>.from(activeState.messages);
              if (buffer.isNotEmpty) {
                finalizedMessages.add(
                  SocraticMessage(
                    id: 'assistant-$assistantSeq',
                    sessionId: sessionId,
                    seq: assistantSeq,
                    role: 'assistant',
                    content: buffer.toString(),
                    createdAt: DateTime.now(),
                  ),
                );
              }
              state = activeState.copyWith(
                messages: finalizedMessages,
                isStreaming: false,
                clearStreamingText: true,
              );
            }
            completer.complete();
          }
        },
        cancelOnError: true,
      );

      await completer.future;
    } catch (e) {
      final activeState = state;
      if (activeState is SocraticActive) {
        state = activeState.copyWith(isStreaming: false);
      }
    }
  }

  /// Requests structured AI synthesis of learner statements for the Commit Dialog.
  Future<CommitDraft?> getCommitDraft() async {
    try {
      return await _repository.getCommitDraft(sessionId);
    } catch (_) {
      return null;
    }
  }

  /// Atomically commits personal definition into vocabulary library.
  Future<CommitResult?> commitSession({
    required String personalDefinition,
    String? exampleSentence,
    String? contextualNotes,
  }) async {
    final currentState = state;
    if (currentState is! SocraticActive) return null;

    try {
      final result = await _repository.commitSession(
        sessionId: sessionId,
        personalDefinition: personalDefinition,
        exampleSentence: exampleSentence,
        contextualNotes: contextualNotes,
      );

      state = SocraticCommitted(
        session: currentState.session,
        result: result,
      );
      return result;
    } catch (e) {
      return null;
    }
  }

  /// Explicitly abandons an ongoing session.
  Future<void> abandonSession() async {
    final currentState = state;
    if (currentState is! SocraticActive) return;

    try {
      final updatedSession = await _repository.abandonSession(sessionId);
      state = currentState.copyWith(session: updatedSession);
    } catch (_) {}
  }

  /// Resumes an abandoned session.
  Future<void> resumeSession() async {
    final currentState = state;
    if (currentState is! SocraticActive) return;

    try {
      final updatedSession = await _repository.resumeSession(sessionId);
      state = currentState.copyWith(session: updatedSession);
    } catch (_) {}
  }
}

/// Family provider mapping each session ID to its isolated conversation state.
final socraticSessionNotifierProvider = StateNotifierProvider.family<
    SocraticSessionNotifier, SocraticSessionState, String>((ref, sessionId) {
  final repository = ref.watch(socraticRepositoryProvider);
  return SocraticSessionNotifier(
    sessionId: sessionId,
    repository: repository,
  );
});
