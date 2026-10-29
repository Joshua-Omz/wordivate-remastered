# Subject-Matter Guide: Client Authentication, Session Lifecycle, & Reactive Route Guards

## 1. Concept & Systems 'Why'

### 1.1 Declarative Navigation vs. Imperative Routing
In early mobile and single-page applications, developers often navigate imperatively:
```dart
// Anti-pattern: Imperative navigation directly in UI
onPressed: () {
  context.go('/home');
}
```
**The Vulnerability:** Imperative navigation creates fractured security boundaries. If an access token expires in the background, or if an HTTP interceptor catches a `401 Unauthorized`, an imperative system requires every individual screen to verify authentication status, leading to race conditions and "back-button leaks."

**The Architectural Solution:** Declarative Route Guards via `GoRouter.redirect`:
- Routing is treated as a pure projection of application state:
  $$\text{AuthState} \longrightarrow \text{GoRouter Guard} \longrightarrow \text{Active Screen}$$
- A centralized `RouterNotifier` observes Riverpod's `authNotifierProvider`. Whenever authentication state transitions (e.g. from `Unauthenticated` to `Authenticated`, or vice versa), `GoRouter`'s `refreshListenable` automatically triggers `redirect` to enforce security rules globally.

### 1.2 Encrypted Storage on Mobile Devices
Plaintext local stores (`SharedPreferences` on Android, `UserDefaults` on iOS) are readable via root access, device backup tools, or physical extraction:
- In Wordivate, session JWT tokens are stored using `FlutterSecureStorage`:
  - **Android:** Uses Android Keystore and AES-256 GCM encryption (`EncryptedSharedPreferences`).
  - **iOS:** Uses Apple Keychain services (`KeychainAccessibility.first_unlock`).

---

## 2. Technical Deep-Dive

### 2.1 The Sealed `AuthState` Pattern
Dart 3 sealed classes guarantee exhaustive type-checking without runtime fallthroughs:

```dart
sealed class AuthState {
  const AuthState();
}

class AuthInitial extends AuthState { ... }     // Cold boot rehydration
class AuthLoading extends AuthState { ... }     // Async network request in flight
class Authenticated extends AuthState { ... }   // Active session with verified JWT & User
class Unauthenticated extends AuthState { ... } // No session or invalid credentials
```

### 2.2 Bridging Riverpod to GoRouter (`RouterNotifier`)
`GoRouter` expects a `Listenable` for its `refreshListenable` property. We bridge Riverpod's `StateNotifier` to `Listenable` via a lightweight adapter:

```dart
class RouterNotifier extends ChangeNotifier {
  final Ref _ref;

  RouterNotifier(this._ref) {
    _ref.listen<AuthState>(
      authNotifierProvider,
      (_, __) => notifyListeners(),
    );
  }

  String? redirect(BuildContext context, GoRouterState state) {
    final authState = _ref.read(authNotifierProvider);
    final isLoggingIn = state.matchedLocation == RouteNames.login;
    final isRegistering = state.matchedLocation == RouteNames.register;
    final isAuthRoute = isLoggingIn || isRegistering;

    // Prevent flashing protected screens while rehydrating from secure storage
    if (authState is AuthInitial) {
      return isAuthRoute ? null : RouteNames.login;
    }

    if (authState is Unauthenticated) {
      return isAuthRoute ? null : RouteNames.login;
    }

    if (authState is Authenticated) {
      return isAuthRoute ? RouteNames.home : null;
    }

    return null;
  }
}
```

---

## 3. Architecture & Visual Flow

![Client Authentication & Session Lifecycle Flow](../diagrams/client_auth_flow.svg)

### Step-by-Step Flow Walkthrough:

1. **User Input & Client-Side Validation:**
   - The learner enters their credentials on `LoginScreen` or `RegisterScreen`.
   - `FormState.validate()` verifies format (valid email regex, minimum 8 characters, password matching) before any network packet is dispatched.
2. **State Transition to `AuthLoading`:**
   - `AuthNotifier.login` or `AuthNotifier.register` transitions `AuthState` to `AuthLoading`.
   - `WordButton` displays a centered `CircularProgressIndicator` and inputs are disabled to prevent duplicate submissions.
3. **HTTP Authentication via Dio:**
   - `AuthRepositoryImpl` posts credentials to the Go backend (`POST /v1/auth/login` or `POST /v1/auth/register`).
4. **Encrypted Persistence:**
   - Upon receiving HTTP 200/201 with JWT and user metadata, `AuthRepositoryImpl` saves `token`, `user_id`, and `email` to `FlutterSecureStorage`.
5. **State Transition to `Authenticated`:**
   - `AuthNotifier` emits `Authenticated(user: User, token: String)`.
6. **Reactive Redirection:**
   - `RouterNotifier` receives the state update via `_ref.listen` and fires `notifyListeners()`.
   - `GoRouter`'s declarative `redirect` detects an authenticated user on `/login` or `/register` and seamlessly transitions them to `/home`.
7. **Protected Request Interception:**
   - On all subsequent API calls to `/v1/words`, `/v1/sessions`, or `/v1/recall`, `AuthInterceptor` reads the token from storage and injects `Authorization: Bearer <token>`.
   - If a `401 Unauthorized` response is encountered, the token is purged and the learner is routed back to `/login`.

---

## 4. Verification & Testing

### 4.1 Running the Automated Test Suite
Execute the Flutter test suite covering the auth notifier, shell redirects, and security:
```bash
cd client
flutter test test/features/auth/auth_notifier_test.dart test/core/app_shell_test.dart
```

*Expected Result:*
- `AuthNotifier Unit Tests initializes with AuthInitial then rehydrates Authenticated when session exists` [PASS]
- `AuthNotifier Unit Tests login transitions to AuthLoading then Authenticated upon successful credentials` [PASS]
- `AuthNotifier Unit Tests login transitions to Unauthenticated with error message upon invalid credentials` [PASS]
- `AuthNotifier Unit Tests register transitions to AuthLoading then Authenticated upon successful registration` [PASS]
- `AuthNotifier Unit Tests logout clears credentials and transitions state to Unauthenticated` [PASS]
- `App Bootstrap & Shell Navigation Test Suite Unauthenticated app boot redirects to LoginScreen` [PASS]
- `App Bootstrap & Shell Navigation Test Suite Authenticated app boot displays 4-destination navigation shell and HomeScreen` [PASS]

### 4.2 Manual Device / Simulator Verification

1. **Cold Boot Unauthenticated Launch:**
   - Launch app on clean simulator or emulator.
   - Verify the initial screen rendered is `LoginScreen` with header "Welcome to Wordivate".
2. **Client-Side Form Validation:**
   - Enter an invalid email (e.g. `scholar`) and a short password (`123`).
   - Tap "Sign In". Verify inline red validation errors:
     - `"Please enter a valid email address"`
     - `"Password must be at least 8 characters"`
3. **Password Obscure Toggle:**
   - Tap the eye icon in the password field. Verify text toggles between masked bullets and cleartext.
4. **Sign In & Automatic Shell Redirection:**
   - Enter valid registered credentials (`scholar@wordivate.com`, `secretPassword123!`).
   - Tap "Sign In". Verify the loading spinner appears on the button, followed immediately by redirection to the 4-tab `HomeScreen`.
5. **Profile Display & Sign Out:**
   - Tap the **Profile** tab in the bottom navigation shell.
   - Verify `scholar@wordivate.com` and initial badge `S` are displayed.
   - Tap "Sign Out". Verify the session token is purged and `GoRouter` automatically redirects to `LoginScreen`.
