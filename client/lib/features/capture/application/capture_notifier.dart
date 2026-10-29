// Purpose: Application StateNotifier orchestrating lexical lookup, sense preview, and Socratic session creation.
// Architecture: client/lib/features/capture/application/capture_notifier.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/failure.dart';
import '../data/capture_repository.dart';
import '../domain/capture_models.dart';
import '../domain/capture_state.dart';

/// Notifier managing word capture lifecycle: real-time lexical lookup, sense selection, and session startup.
class CaptureNotifier extends StateNotifier<CaptureState> {
  final CaptureRepository _repository;

  CaptureNotifier({required CaptureRepository repository})
      : _repository = repository,
        super(const CaptureInitial());

  /// Performs a lexical dictionary lookup against the backend.
  Future<void> lookup(String word) async {
    final trimmed = word.trim();
    if (trimmed.isEmpty) {
      state = const CaptureInitial();
      return;
    }

    state = CaptureSearching(trimmed);
    try {
      final result = await _repository.lookupWord(trimmed);
      state = CaptureLoaded(
        result: result,
        selectedSense: result.senses.isNotEmpty ? result.senses.first : null,
      );
    } on NotFoundFailure catch (f) {
      state = CaptureFailure(f.message, isNotFound: true);
    } on Failure catch (f) {
      state = CaptureFailure(f.message);
    } catch (e) {
      state = CaptureFailure(e.toString());
    }
  }

  /// Updates the user-selected lexical sense when a word has multiple definitions.
  void selectSense(SenseItem sense) {
    final currentState = state;
    if (currentState is CaptureLoaded) {
      state = currentState.copyWith(selectedSense: sense);
    }
  }

  /// Initiates or idempotently resumes a Socratic session for the captured term.
  Future<StartSessionResult?> startSession({
    required String wordText,
    String? contextNote,
  }) async {
    final currentState = state;
    String? selectedSenseKey;
    if (currentState is CaptureLoaded) {
      selectedSenseKey = currentState.selectedSense?.senseKey;
    }

    state = const CaptureStarting();
    try {
      final result = await _repository.startSession(
        wordText: wordText,
        contextNote: contextNote,
        selectedSenseKey: selectedSenseKey,
      );
      state = CaptureSuccess(result);
      return result;
    } on Failure catch (f) {
      state = CaptureFailure(f.message);
      return null;
    } catch (e) {
      state = CaptureFailure(e.toString());
      return null;
    }
  }

  /// Resets the capture workflow back to its initial clean state.
  void reset() {
    state = const CaptureInitial();
  }
}

/// Central Riverpod provider for the Capture workflow state.
final captureNotifierProvider =
    StateNotifierProvider<CaptureNotifier, CaptureState>((ref) {
  final repository = ref.watch(captureRepositoryProvider);
  return CaptureNotifier(repository: repository);
});
