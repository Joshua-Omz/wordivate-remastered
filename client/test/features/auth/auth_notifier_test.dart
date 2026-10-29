// Purpose: Unit test suite for AuthNotifier state management and session lifecycle.
// Architecture: client/test/features/auth/auth_notifier_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:wordivate/core/network/failure.dart';
import 'package:wordivate/features/auth/data/auth_repository.dart';
import 'package:wordivate/features/auth/domain/auth_state.dart';
import 'package:wordivate/features/auth/domain/user.dart';
import 'package:wordivate/features/auth/presentation/auth_notifier.dart';

/// Test mock implementation of AuthRepository contract.
class MockAuthRepository implements AuthRepository {
  AuthResult? checkAuthStatusResult;
  Object? checkAuthStatusError;

  AuthResult? loginResult;
  Object? loginError;

  AuthResult? registerResult;
  Object? registerError;

  bool logoutCalled = false;
  String? tokenToReturn;

  @override
  Future<AuthResult?> checkAuthStatus() async {
    if (checkAuthStatusError != null) throw checkAuthStatusError!;
    return checkAuthStatusResult;
  }

  @override
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    if (loginError != null) throw loginError!;
    return loginResult!;
  }

  @override
  Future<AuthResult> register({
    required String email,
    required String password,
  }) async {
    if (registerError != null) throw registerError!;
    return registerResult!;
  }

  @override
  Future<void> logout() async {
    logoutCalled = true;
  }

  @override
  Future<String?> getToken() async {
    return tokenToReturn;
  }
}

void main() {
  late MockAuthRepository mockRepository;
  const testUser = User(
    id: '11111111-2222-3333-4444-555555555555',
    email: 'scholar@wordivate.com',
  );
  const testToken = 'mock.jwt.token';

  setUp(() {
    mockRepository = MockAuthRepository();
  });

  group('AuthNotifier Unit Tests', () {
    test('initializes with AuthInitial then rehydrates Authenticated when session exists', () async {
      mockRepository.checkAuthStatusResult = (user: testUser, token: testToken);

      final notifier = AuthNotifier(repository: mockRepository);
      expect(notifier.state, isA<AuthInitial>());

      // Allow asynchronous checkAuth to complete
      await Future<void>.delayed(Duration.zero);

      expect(notifier.state, isA<Authenticated>());
      final authState = notifier.state as Authenticated;
      expect(authState.user.email, 'scholar@wordivate.com');
      expect(authState.token, testToken);
    });

    test('initializes with Unauthenticated when no stored session exists', () async {
      mockRepository.checkAuthStatusResult = null;

      final notifier = AuthNotifier(repository: mockRepository);
      await Future<void>.delayed(Duration.zero);

      expect(notifier.state, isA<Unauthenticated>());
      final authState = notifier.state as Unauthenticated;
      expect(authState.errorMessage, isNull);
    });

    test('login transitions to AuthLoading then Authenticated upon successful credentials', () async {
      mockRepository.checkAuthStatusResult = null;
      mockRepository.loginResult = (user: testUser, token: testToken);

      final notifier = AuthNotifier(repository: mockRepository);
      await Future<void>.delayed(Duration.zero);

      final states = <AuthState>[];
      notifier.addListener(states.add);

      await notifier.login(email: 'scholar@wordivate.com', password: 'password123');

      expect(states, [
        isA<Unauthenticated>(),
        isA<AuthLoading>(),
        isA<Authenticated>(),
      ]);

      final finalState = notifier.state as Authenticated;
      expect(finalState.user.id, testUser.id);
      expect(finalState.token, testToken);
    });

    test('login transitions to Unauthenticated with error message upon invalid credentials', () async {
      mockRepository.checkAuthStatusResult = null;
      mockRepository.loginError = const AuthFailure('Invalid email or password');

      final notifier = AuthNotifier(repository: mockRepository);
      await Future<void>.delayed(Duration.zero);

      await notifier.login(email: 'scholar@wordivate.com', password: 'wrongpassword');

      expect(notifier.state, isA<Unauthenticated>());
      final authState = notifier.state as Unauthenticated;
      expect(authState.errorMessage, 'Invalid email or password');
    });

    test('register transitions to AuthLoading then Authenticated upon successful registration', () async {
      mockRepository.checkAuthStatusResult = null;
      mockRepository.registerResult = (user: testUser, token: testToken);

      final notifier = AuthNotifier(repository: mockRepository);
      await Future<void>.delayed(Duration.zero);

      await notifier.register(email: 'newuser@wordivate.com', password: 'newpassword123');

      expect(notifier.state, isA<Authenticated>());
      final authState = notifier.state as Authenticated;
      expect(authState.user.email, testUser.email);
    });

    test('register transitions to Unauthenticated with error message when user already exists', () async {
      mockRepository.checkAuthStatusResult = null;
      mockRepository.registerError = const ValidationFailure('Email already registered');

      final notifier = AuthNotifier(repository: mockRepository);
      await Future<void>.delayed(Duration.zero);

      await notifier.register(email: 'existing@wordivate.com', password: 'password123');

      expect(notifier.state, isA<Unauthenticated>());
      final authState = notifier.state as Unauthenticated;
      expect(authState.errorMessage, 'Email already registered');
    });

    test('logout clears credentials and transitions state to Unauthenticated', () async {
      mockRepository.checkAuthStatusResult = (user: testUser, token: testToken);

      final notifier = AuthNotifier(repository: mockRepository);
      await Future<void>.delayed(Duration.zero);
      expect(notifier.state, isA<Authenticated>());

      await notifier.logout();

      expect(mockRepository.logoutCalled, isTrue);
      expect(notifier.state, isA<Unauthenticated>());
    });
  });
}
