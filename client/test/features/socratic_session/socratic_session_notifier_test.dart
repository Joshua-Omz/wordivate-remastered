// Purpose: Unit test suite for SocraticSessionNotifier state management, SSE token streaming, and commit flow.
// Architecture: client/test/features/socratic_session/socratic_session_notifier_test.dart

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:wordivate/core/network/failure.dart';
import 'package:wordivate/features/socratic_session/application/socratic_notifier.dart';
import 'package:wordivate/features/socratic_session/data/socratic_repository.dart';
import 'package:wordivate/features/socratic_session/domain/socratic_models.dart';
import 'package:wordivate/features/socratic_session/domain/socratic_state.dart';

class MockSocraticRepository implements SocraticRepository {
  SessionHistoryResult? sessionHistoryResult;
  Object? sessionHistoryError;

  List<StreamTokenEvent> streamEvents = [];
  Object? streamError;

  CommitDraft? commitDraftResult;
  Object? commitDraftError;

  CommitResult? commitSessionResult;
  Object? commitSessionError;

  SocraticSession? abandonResult;
  SocraticSession? resumeResult;

  String? lastSentContent;
  String? lastPersonalDef;

  @override
  Future<SessionHistoryResult> getSession(String sessionId) async {
    if (sessionHistoryError != null) throw sessionHistoryError!;
    return sessionHistoryResult!;
  }

  @override
  Stream<StreamTokenEvent> sendMessageStream(String sessionId, String content) async* {
    lastSentContent = content;
    if (streamError != null) throw streamError!;
    for (final event in streamEvents) {
      yield event;
    }
  }

  @override
  Future<SocraticSession> abandonSession(String sessionId) async {
    return abandonResult!;
  }

  @override
  Future<SocraticSession> resumeSession(String sessionId) async {
    return resumeResult!;
  }

  @override
  Future<CommitDraft> getCommitDraft(String sessionId) async {
    if (commitDraftError != null) throw commitDraftError!;
    return commitDraftResult!;
  }

  @override
  Future<CommitResult> commitSession({
    required String sessionId,
    required String personalDefinition,
    String? exampleSentence,
    String? contextualNotes,
    String? selectedSenseKey,
    String understandingFlag = 'ok',
  }) async {
    lastPersonalDef = personalDefinition;
    if (commitSessionError != null) throw commitSessionError!;
    return commitSessionResult!;
  }
}

void main() {
  late MockSocraticRepository mockRepository;

  final testSession = SocraticSession(
    id: 'session-123',
    userId: 'user-456',
    wordText: 'mitigate',
    headwordKey: 'mitigate',
    status: 'active',
    promptVersion: 'v1.0',
    createdAt: DateTime.now(),
    lastActiveAt: DateTime.now(),
  );

  final testInitialMessage = SocraticMessage(
    id: 'msg-1',
    sessionId: 'session-123',
    seq: 1,
    role: 'assistant',
    content: 'What steps could a leader take to soften an impending crisis?',
    createdAt: DateTime.now(),
  );

  final testDraft = const CommitDraft(
    verdict: 'sufficient',
    reasoning: 'Demonstrated clear causal understanding.',
    candidatePersonalDefinition: 'To proactively lessen severity.',
    promptVersion: 'v1.0',
  );

  final testCommitResult = const CommitResult(
    entryId: 'entry-789',
    wordText: 'mitigate',
    officialDefinition: 'Make less severe.',
    personalDefinition: 'To proactively lessen severity.',
    understandingFlag: 'ok',
  );

  setUp(() {
    mockRepository = MockSocraticRepository();
    mockRepository.sessionHistoryResult = (
      session: testSession,
      messages: [testInitialMessage],
    );
  });

  group('SocraticSessionNotifier Unit Tests', () {
    test('initializes with SocraticLoading then transitions to SocraticActive with history', () async {
      final notifier = SocraticSessionNotifier(
        sessionId: 'session-123',
        repository: mockRepository,
      );

      expect(notifier.state, isA<SocraticLoading>());

      await Future<void>.delayed(Duration.zero);

      expect(notifier.state, isA<SocraticActive>());
      final active = notifier.state as SocraticActive;
      expect(active.session.wordText, 'mitigate');
      expect(active.messages.length, 1);
      expect(active.messages.first.content, contains('soften an impending crisis'));
    });

    test('loadSession transitions to SocraticError on network failure', () async {
      mockRepository.sessionHistoryError = const NetworkFailure('Connection refused');

      final notifier = SocraticSessionNotifier(
        sessionId: 'session-123',
        repository: mockRepository,
      );

      await Future<void>.delayed(Duration.zero);

      expect(notifier.state, isA<SocraticError>());
      final errorState = notifier.state as SocraticError;
      expect(errorState.message, 'Connection refused');
    });

    test('sendMessage optimistically appends user turn and accumulates SSE streaming tokens', () async {
      mockRepository.streamEvents = [
        const StreamTokenEvent(type: 'token', token: 'Excellent '),
        const StreamTokenEvent(type: 'token', token: 'reflection.'),
        const StreamTokenEvent(type: 'done', done: true, seq: 3),
      ];

      final notifier = SocraticSessionNotifier(
        sessionId: 'session-123',
        repository: mockRepository,
      );
      await Future<void>.delayed(Duration.zero);

      await notifier.sendMessage('I would take defensive measures early.');

      expect(mockRepository.lastSentContent, 'I would take defensive measures early.');
      expect(notifier.state, isA<SocraticActive>());

      final active = notifier.state as SocraticActive;
      // Should now contain: 1. initial assistant, 2. user turn, 3. finalized streamed assistant
      expect(active.messages.length, 3);
      expect(active.messages[1].isUser, isTrue);
      expect(active.messages[1].content, 'I would take defensive measures early.');
      expect(active.messages[2].isAssistant, isTrue);
      expect(active.messages[2].content, 'Excellent reflection.');
      expect(active.isStreaming, isFalse);
    });

    test('getCommitDraft fetches AI synthesis draft', () async {
      mockRepository.commitDraftResult = testDraft;

      final notifier = SocraticSessionNotifier(
        sessionId: 'session-123',
        repository: mockRepository,
      );
      await Future<void>.delayed(Duration.zero);

      final draft = await notifier.getCommitDraft();

      expect(draft, isNotNull);
      expect(draft?.verdict, 'sufficient');
      expect(draft?.candidatePersonalDefinition, 'To proactively lessen severity.');
    });

    test('commitSession commits personal definition and transitions to SocraticCommitted', () async {
      mockRepository.commitSessionResult = testCommitResult;

      final notifier = SocraticSessionNotifier(
        sessionId: 'session-123',
        repository: mockRepository,
      );
      await Future<void>.delayed(Duration.zero);

      final result = await notifier.commitSession(
        personalDefinition: 'To proactively lessen severity.',
      );

      expect(mockRepository.lastPersonalDef, 'To proactively lessen severity.');
      expect(result?.entryId, 'entry-789');
      expect(notifier.state, isA<SocraticCommitted>());
    });

    test('abandonSession updates session status to abandoned', () async {
      final abandonedSession = SocraticSession(
        id: 'session-123',
        userId: 'user-456',
        wordText: 'mitigate',
        headwordKey: 'mitigate',
        status: 'abandoned',
        promptVersion: 'v1.0',
        createdAt: DateTime.now(),
        lastActiveAt: DateTime.now(),
      );
      mockRepository.abandonResult = abandonedSession;

      final notifier = SocraticSessionNotifier(
        sessionId: 'session-123',
        repository: mockRepository,
      );
      await Future<void>.delayed(Duration.zero);

      await notifier.abandonSession();

      final active = notifier.state as SocraticActive;
      expect(active.session.isAbandoned, isTrue);
    });
  });
}
