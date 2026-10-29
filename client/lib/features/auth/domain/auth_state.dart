import 'user.dart';

/// Sealed representation of application authentication and session state.
sealed class AuthState {
  const AuthState();
}

/// Cold boot state before secure storage has been inspected.
class AuthInitial extends AuthState {
  const AuthInitial();
}

/// Asynchronous authentication or registration operation in flight.
class AuthLoading extends AuthState {
  const AuthLoading();
}

/// Active session authenticated with a verified JWT and User profile.
class Authenticated extends AuthState {
  final User user;
  final String token;

  const Authenticated({
    required this.user,
    required this.token,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Authenticated &&
          runtimeType == other.runtimeType &&
          user == other.user &&
          token == other.token;

  @override
  int get hashCode => user.hashCode ^ token.hashCode;

  @override
  String toString() => 'Authenticated(user: ${user.email})';
}

/// No active session; user must authenticate via login or registration.
class Unauthenticated extends AuthState {
  final String? errorMessage;

  const Unauthenticated([this.errorMessage]);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Unauthenticated &&
          runtimeType == other.runtimeType &&
          errorMessage == other.errorMessage;

  @override
  int get hashCode => errorMessage.hashCode;

  @override
  String toString() => 'Unauthenticated(errorMessage: $errorMessage)';
}
