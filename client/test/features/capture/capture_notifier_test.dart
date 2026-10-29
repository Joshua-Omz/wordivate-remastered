// Purpose: Unit test suite for CaptureNotifier state management, lexical lookup, and session creation.
// Architecture: client/test/features/capture/capture_notifier_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:wordivate/core/network/failure.dart';
import 'package:wordivate/features/capture/application/capture_notifier.dart';
import 'package:wordivate/features/capture/data/capture_repository.dart';
import 'package:wordivate/features/capture/domain/capture_models.dart';
import 'package:wordivate/features/capture/domain/capture_state.dart';

/// Test mock implementation of the CaptureRepository contract.
class MockCaptureRepository implements CaptureRepository {
  LookupResult? lookupResult;
  Object? lookupError;

  StartSessionResult? startSessionResult;
  Object? startSessionError;

  String? lastWordLookup;
  String? lastWordStartSession;
  String? lastContextNote;
  String? lastSelectedSenseKey;

  @override
  Future<LookupResult> lookupWord(String word) async {
    lastWordLookup = word;
    if (lookupError != null) throw lookupError!;
    return lookupResult!;
  }

  @override
  Future<StartSessionResult> startSession({
    required String wordText,
    String? contextNote,
    String? selectedSenseKey,
  }) async {
    lastWordStartSession = wordText;
    lastContextNote = contextNote;
    lastSelectedSenseKey = selectedSenseKey;
    if (startSessionError != null) throw startSessionError!;
    return startSessionResult!;
  }
}

void main() {
  late MockCaptureRepository mockRepository;

  const testSense1 = SenseItem(
    senseKey: 'ephemeral:adj:1',
    partOfSpeech: 'adjective',
    definition: 'Lasting for a very short time.',
    example: 'Fashions are ephemeral.',
    synonyms: ['transitory', 'fleeting'],
  );

  const testSense2 = SenseItem(
    senseKey: 'ephemeral:n:1',
    partOfSpeech: 'noun',
    definition: 'An ephemeral plant or insect.',
  );

  const testLookupResult = LookupResult(
    wordText: 'ephemeral',
    headwordKey: 'ephemeral',
    phonetic: '/ɪˈfɛm.ər.əl/',
    snapshotId: 'snap-123',
    source: 'free_dictionary_api',
    senses: [testSense1, testSense2],
  );

  const testSessionResult = StartSessionResult(
    sessionId: 'session-456',
    wordText: 'ephemeral',
    headwordKey: 'ephemeral',
    status: 'active',
    snapshotId: 'snap-123',
    isResumed: false,
    promptVersion: 'v1.0',
  );

  setUp(() {
    mockRepository = MockCaptureRepository();
  });

  group('CaptureNotifier Unit Tests', () {
    test('initializes with CaptureInitial', () {
      final notifier = CaptureNotifier(repository: mockRepository);
      expect(notifier.state, isA<CaptureInitial>());
    });

    test('lookup transitions to CaptureSearching then CaptureLoaded upon success', () async {
      mockRepository.lookupResult = testLookupResult;
      final notifier = CaptureNotifier(repository: mockRepository);

      final states = <CaptureState>[];
      notifier.addListener(states.add);

      await notifier.lookup('ephemeral');

      expect(mockRepository.lastWordLookup, 'ephemeral');
      expect(states, [
        isA<CaptureInitial>(),
        isA<CaptureSearching>(),
        isA<CaptureLoaded>(),
      ]);

      final loadedState = notifier.state as CaptureLoaded;
      expect(loadedState.result.wordText, 'ephemeral');
      expect(loadedState.result.senses.length, 2);
      expect(loadedState.selectedSense, testSense1);
    });

    test('lookup transitions to CaptureFailure with isNotFound=true on 404', () async {
      mockRepository.lookupError = const NotFoundFailure('Word not found in dictionary');
      final notifier = CaptureNotifier(repository: mockRepository);

      await notifier.lookup('nonexistentword');

      expect(notifier.state, isA<CaptureFailure>());
      final failureState = notifier.state as CaptureFailure;
      expect(failureState.isNotFound, isTrue);
      expect(failureState.message, 'Word not found in dictionary');
    });

    test('lookup transitions to CaptureFailure on general network failure', () async {
      mockRepository.lookupError = const NetworkFailure('Connection timed out');
      final notifier = CaptureNotifier(repository: mockRepository);

      await notifier.lookup('ephemeral');

      expect(notifier.state, isA<CaptureFailure>());
      final failureState = notifier.state as CaptureFailure;
      expect(failureState.isNotFound, isFalse);
      expect(failureState.message, 'Connection timed out');
    });

    test('selectSense updates selectedSense when state is CaptureLoaded', () async {
      mockRepository.lookupResult = testLookupResult;
      final notifier = CaptureNotifier(repository: mockRepository);

      await notifier.lookup('ephemeral');
      expect((notifier.state as CaptureLoaded).selectedSense, testSense1);

      notifier.selectSense(testSense2);
      expect((notifier.state as CaptureLoaded).selectedSense, testSense2);
    });

    test('startSession dispatches selected sense and transitions to CaptureSuccess', () async {
      mockRepository.lookupResult = testLookupResult;
      mockRepository.startSessionResult = testSessionResult;
      final notifier = CaptureNotifier(repository: mockRepository);

      await notifier.lookup('ephemeral');
      notifier.selectSense(testSense2);

      final result = await notifier.startSession(
        wordText: 'ephemeral',
        contextNote: 'Reading philosophy books.',
      );

      expect(mockRepository.lastWordStartSession, 'ephemeral');
      expect(mockRepository.lastContextNote, 'Reading philosophy books.');
      expect(mockRepository.lastSelectedSenseKey, testSense2.senseKey);
      expect(result?.sessionId, 'session-456');
      expect(notifier.state, isA<CaptureSuccess>());
    });

    test('startSession transitions to CaptureFailure on server error', () async {
      mockRepository.startSessionError = const ServerFailure('Database error', 500);
      final notifier = CaptureNotifier(repository: mockRepository);

      final result = await notifier.startSession(wordText: 'ephemeral');

      expect(result, isNull);
      expect(notifier.state, isA<CaptureFailure>());
      final failureState = notifier.state as CaptureFailure;
      expect(failureState.message, 'Database error');
    });

    test('reset restores state to CaptureInitial', () async {
      mockRepository.lookupResult = testLookupResult;
      final notifier = CaptureNotifier(repository: mockRepository);

      await notifier.lookup('ephemeral');
      expect(notifier.state, isA<CaptureLoaded>());

      notifier.reset();
      expect(notifier.state, isA<CaptureInitial>());
    });
  });
}
