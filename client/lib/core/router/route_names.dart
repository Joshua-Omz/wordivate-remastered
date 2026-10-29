/// Centralized route paths for GoRouter navigation.
class RouteNames {
  RouteNames._();

  // Root / Auth
  static const String root = '/';
  static const String login = '/login';
  static const String register = '/register';

  // Bottom Navigation Shell Branches
  static const String home = '/home';
  static const String library = '/library';
  static const String recall = '/recall';
  static const String profile = '/profile';

  // Feature Fullscreen & Modal Routes
  static const String capture = '/capture';
  static const String session = '/session/:id';
  static String sessionPath(String id) => '/session/$id';

  static const String wordDetail = '/words/:id';
  static String wordDetailPath(String id) => '/words/$id';
}
