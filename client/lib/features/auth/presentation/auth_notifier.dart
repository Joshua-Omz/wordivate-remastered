import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/failure.dart';
import '../data/auth_repository.dart';
import '../domain/auth_state.dart';

/// StateNotifier orchestrating session lifecycle transitions:
/// boot verification, credential login, registration, and logout.
class AuthNotifier extends StateNotifier<AuthState> {
  final AuthRepository _repository;

  AuthNotifier({required AuthRepository repository})
      : _repository = repository,
        super(const AuthInitial()) {
    checkAuth();
  }

  /// Inspects encrypted platform storage to rehydrate session on cold boot.
  Future<void> checkAuth() async {
    try {
      final session = await _repository.checkAuthStatus();
      if (session != null) {
        state = Authenticated(user: session.user, token: session.token);
      } else {
        state = const Unauthenticated();
      }
    } catch (_) {
      state = const Unauthenticated();
    }
  }

  /// Authenticates an existing learner against the Go backend.
  Future<void> login({
    required String email,
    required String password,
  }) async {
    state = const AuthLoading();
    try {
      final result = await _repository.login(
        email: email,
        password: password,
      );
      state = Authenticated(user: result.user, token: result.token);
    } on Failure catch (f) {
      state = Unauthenticated(f.message);
    } catch (e) {
      state = Unauthenticated(e.toString());
    }
  }

  /// Registers a new learner account and persists the resulting session.
  Future<void> register({
    required String email,
    required String password,
  }) async {
    state = const AuthLoading();
    try {
      final result = await _repository.register(
        email: email,
        password: password,
      );
      state = Authenticated(user: result.user, token: result.token);
    } on Failure catch (f) {
      state = Unauthenticated(f.message);
    } catch (e) {
      state = Unauthenticated(e.toString());
    }
  }

  /// Terminates active session and purges cryptographic keys from storage.
  Future<void> logout() async {
    await _repository.logout();
    state = const Unauthenticated();
  }
}

/// Central Riverpod provider for application authentication state.
final authNotifierProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final repository = ref.watch(authRepositoryProvider);
  return AuthNotifier(repository: repository);
});
