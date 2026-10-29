/// Sealed/abstract domain failure representation for Wordivate.
/// Converts technical exceptions (DioException, SocketException, SQLError)
/// into user-friendly and actionable failure types.
abstract class Failure implements Exception {
  final String message;
  final String? code;

  const Failure(this.message, {this.code});

  @override
  String toString() => 'Failure(message: $message, code: $code)';
}

/// Network connectivity issues (timeout, offline, DNS lookup failure).
class NetworkFailure extends Failure {
  const NetworkFailure([
    super.message = 'No internet connection. Please check your network.',
    String? code,
  ]) : super(code: code);
}

/// Authentication & authorization failures (401 Unauthorized, invalid token).
class AuthFailure extends Failure {
  const AuthFailure([
    super.message = 'Session expired. Please log in again.',
    String? code = 'UNAUTHORIZED',
  ]) : super(code: code);
}

/// Server-side errors (500 Internal Server Error, 502 Bad Gateway).
class ServerFailure extends Failure {
  final int? statusCode;
  const ServerFailure([
    super.message = 'Server encountered an unexpected error.',
    this.statusCode,
    String? code,
  ]) : super(code: code);
}

/// Client request validation errors (400 Bad Request, 422 Unprocessable Entity).
class ValidationFailure extends Failure {
  final Map<String, dynamic>? details;
  const ValidationFailure(
    super.message, {
    this.details,
    super.code = 'VALIDATION_ERROR',
  });
}

/// Resource not found (404 Not Found).
class NotFoundFailure extends Failure {
  const NotFoundFailure([
    super.message = 'Requested resource not found.',
    String? code = 'NOT_FOUND',
  ]) : super(code: code);
}

/// Local SQLite storage failures.
class DatabaseFailure extends Failure {
  const DatabaseFailure([
    super.message = 'Failed to access local offline database.',
    String? code,
  ]) : super(code: code);
}
