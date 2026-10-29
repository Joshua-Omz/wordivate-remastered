// Purpose: Test suite verifying application bootstrap, authentication redirects, and authenticated navigation shell.
// Architecture: client/test/core/app_shell_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordivate/core/theme/app_theme.dart';
import 'package:wordivate/features/auth/data/auth_repository.dart';
import 'package:wordivate/features/auth/domain/user.dart';
import 'package:wordivate/main.dart';

class MockAuthenticatedAuthRepository implements AuthRepository {
  @override
  Future<AuthResult?> checkAuthStatus() async {
    return (
      user: const User(id: 'test-user-id', email: 'scholar@wordivate.com'),
      token: 'mock-valid-token',
    );
  }

  @override
  Future<String?> getToken() async => 'mock-valid-token';

  @override
  Future<AuthResult> login({required String email, required String password}) async {
    return (
      user: User(id: 'test-user-id', email: email),
      token: 'mock-valid-token',
    );
  }

  @override
  Future<AuthResult> register({required String email, required String password}) async {
    return (
      user: User(id: 'test-user-id', email: email),
      token: 'mock-valid-token',
    );
  }

  @override
  Future<void> logout() async {}
}

class MockUnauthenticatedAuthRepository implements AuthRepository {
  @override
  Future<AuthResult?> checkAuthStatus() async => null;

  @override
  Future<String?> getToken() async => null;

  @override
  Future<AuthResult> login({required String email, required String password}) async {
    return (
      user: User(id: 'test-user-id', email: email),
      token: 'mock-valid-token',
    );
  }

  @override
  Future<AuthResult> register({required String email, required String password}) async {
    return (
      user: User(id: 'test-user-id', email: email),
      token: 'mock-valid-token',
    );
  }

  @override
  Future<void> logout() async {}
}

void main() {
  group('App Bootstrap & Shell Navigation Test Suite', () {
    testWidgets('Unauthenticated app boot redirects to LoginScreen', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(MockUnauthenticatedAuthRepository()),
          ],
          child: WordivateApp(
            darkTheme: AppTheme.buildDarkTheme(useGoogleFonts: false),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify declarative redirect lands on LoginScreen
      expect(find.text('Welcome to Wordivate'), findsOneWidget);
      expect(find.text('Sign In'), findsOneWidget);
      expect(find.text("Don't have an account? Sign Up"), findsOneWidget);
    });

    testWidgets('Authenticated app boot displays 4-destination navigation shell and HomeScreen', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(MockAuthenticatedAuthRepository()),
          ],
          child: WordivateApp(
            darkTheme: AppTheme.buildDarkTheme(useGoogleFonts: false),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify the 4 bottom navigation tab labels
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Library'), findsOneWidget);
      expect(find.text('Recall'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);

      // Verify quick capture FAB exists
      expect(find.byType(FloatingActionButton), findsOneWidget);

      // Verify initial landing page content
      expect(find.text('What word did you come across?'), findsOneWidget);
    });
  });
}
