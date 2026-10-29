// Purpose: Central declarative navigation router with reactive authentication guards.
// Architecture: client/lib/core/router/app_router.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/adaptive_recall/presentation/recall_screen.dart';
import '../../features/auth/domain/auth_state.dart';
import '../../features/auth/presentation/auth_notifier.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/capture/presentation/capture_modal.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/library/presentation/library_screen.dart';
import '../../features/library/presentation/word_detail_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/socratic_session/presentation/socratic_chat_screen.dart';
import 'navigation_shell.dart';
import 'route_names.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Listenable bridging Riverpod's AuthNotifier state changes to GoRouter's
/// refreshListenable and computing declarative route redirection.
class RouterNotifier extends ChangeNotifier {
  final Ref _ref;

  RouterNotifier(this._ref) {
    _ref.listen<AuthState>(
      authNotifierProvider,
      (_, __) => notifyListeners(),
    );
  }

  /// Evaluates authentication state to protect private routes and redirect
  /// authenticated learners away from the login and registration flows.
  String? redirect(BuildContext context, GoRouterState state) {
    final authState = _ref.read(authNotifierProvider);
    final isLoggingIn = state.matchedLocation == RouteNames.login;
    final isRegistering = state.matchedLocation == RouteNames.register;
    final isAuthRoute = isLoggingIn || isRegistering;

    // During cold boot rehydration from secure storage, hold users on the auth screen
    // to prevent briefly flashing protected UI before storage read finishes.
    if (authState is AuthInitial) {
      return isAuthRoute ? null : RouteNames.login;
    }

    // Unauthenticated learners cannot access protected routes
    if (authState is Unauthenticated) {
      return isAuthRoute ? null : RouteNames.login;
    }

    // Authenticated learners are redirected to the home screen if attempting to access login/register
    if (authState is Authenticated) {
      return isAuthRoute ? RouteNames.home : null;
    }

    return null;
  }
}

/// Provider exposing the RouterNotifier listenable.
final routerNotifierProvider = Provider<RouterNotifier>((ref) {
  return RouterNotifier(ref);
});

/// Central GoRouter provider defining declarative route graph, persistent shell,
/// and full-screen modal destinations.
final routerProvider = Provider<GoRouter>((ref) {
  final routerNotifier = ref.watch(routerNotifierProvider);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: RouteNames.home,
    refreshListenable: routerNotifier,
    redirect: routerNotifier.redirect,
    debugLogDiagnostics: false,
    routes: [
      // Authentication Routes
      GoRoute(
        path: RouteNames.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: RouteNames.register,
        builder: (context, state) => const RegisterScreen(),
      ),

      // Persistent 4-Tab Bottom Navigation Shell
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return NavigationShell(navigationShell: navigationShell);
        },
        branches: [
          // Branch 0: Home
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          // Branch 1: Library
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.library,
                builder: (context, state) => const LibraryScreen(),
              ),
            ],
          ),
          // Branch 2: Adaptive Recall (SRS)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.recall,
                builder: (context, state) => const RecallScreen(),
              ),
            ],
          ),
          // Branch 3: Profile & Settings
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RouteNames.profile,
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),

      // Modal / Fullscreen Navigation Routes
      GoRoute(
        path: RouteNames.capture,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const CaptureModal(),
      ),
      GoRoute(
        path: RouteNames.session,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final sessionId = state.pathParameters['id'] ?? '';
          return SocraticChatScreen(sessionId: sessionId);
        },
      ),
      GoRoute(
        path: RouteNames.wordDetail,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final wordId = state.pathParameters['id'] ?? '';
          return WordDetailScreen(wordId: wordId);
        },
      ),
    ],
  );
});
