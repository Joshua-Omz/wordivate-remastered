/// Centralized registry of backend API endpoints.
/// Routes correspond to the Wordivate Go backend API version 1 (/v1).
class Endpoints {
  Endpoints._();

  /// Base URL defaults to 10.0.2.2:8080 for Android emulator,
  /// or localhost:8080 for desktop/iOS/web.
  static String baseUrl = 'http://10.0.2.2:8080/v1';

  // Auth Routes
  static const String login = '/auth/login';
  static const String register = '/auth/register';
  static const String refreshToken = '/auth/refresh';
  static const String me = '/auth/me';

  // Lexical & Capture Routes
  static const String lookup = '/words/lookup';
  static const String sessions = '/sessions';

  // Socratic Session & Chat Routes
  static String sessionDetail(String id) => '/sessions/$id';
  static String sessionMessages(String id) => '/sessions/$id/messages';
  static String sessionAbandon(String id) => '/sessions/$id/abandon';
  static String sessionResume(String id) => '/sessions/$id/resume';
  static String commitDraft(String id) => '/sessions/$id/commit-draft';
  static String commit(String id) => '/sessions/$id/commit';

  // Vocabulary Library Routes
  static const String words = '/words';
  static String wordDetail(String id) => '/words/$id';

  // Adaptive Recall Engine (SRS) Routes
  static const String recallDue = '/recall/due';
  static const String recallReviews = '/recall/reviews';
}
