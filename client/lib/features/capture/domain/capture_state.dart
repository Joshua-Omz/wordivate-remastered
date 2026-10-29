// Purpose: Sealed state machine representing the lifecycle of lexical lookup and session initiation.
// Architecture: client/lib/features/capture/domain/capture_state.dart

import 'capture_models.dart';

/// Sealed representation of Word Capture UI and asynchronous network states.
sealed class CaptureState {
  const CaptureState();
}

/// Initial resting state before user input or lookup.
class CaptureInitial extends CaptureState {
  const CaptureInitial();
}

/// Lexical lookup query is currently in flight.
class CaptureSearching extends CaptureState {
  final String query;
  const CaptureSearching(this.query);
}

/// Lexical lookup resolved successfully with dictionary senses.
class CaptureLoaded extends CaptureState {
  final LookupResult result;
  final SenseItem? selectedSense;

  const CaptureLoaded({
    required this.result,
    this.selectedSense,
  });

  CaptureLoaded copyWith({
    LookupResult? result,
    SenseItem? selectedSense,
  }) {
    return CaptureLoaded(
      result: result ?? this.result,
      selectedSense: selectedSense ?? this.selectedSense,
    );
  }
}

/// Session creation/resumption request is in flight.
class CaptureStarting extends CaptureState {
  const CaptureStarting();
}

/// Session initialized or resumed successfully with a valid session ID.
class CaptureSuccess extends CaptureState {
  final StartSessionResult result;

  const CaptureSuccess(this.result);
}

/// An error occurred during lexical lookup or session creation.
class CaptureFailure extends CaptureState {
  final String message;
  final bool isNotFound;

  const CaptureFailure(this.message, {this.isNotFound = false});
}
