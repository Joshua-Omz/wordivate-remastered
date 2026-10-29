import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Interceptor that attaches the Bearer JWT token to authenticated HTTP requests
/// and detects 401 Unauthorized errors to invoke session cleanup.
class AuthInterceptor extends Interceptor {
  final FlutterSecureStorage _storage;
  final void Function()? _onSessionExpired;

  static const String tokenKey = 'wordivate_jwt_token';

  AuthInterceptor({
    required FlutterSecureStorage storage,
    void Function()? onSessionExpired,
  })  : _storage = storage,
        _onSessionExpired = onSessionExpired;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // Skip token injection for public auth endpoints
    final String path = options.path;
    if (path.contains('/auth/login') || path.contains('/auth/register')) {
      return handler.next(options);
    }

    try {
      final String? token = await _storage.read(key: tokenKey);
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    } catch (_) {
      // If secure storage read fails, continue without header
    }

    return handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.response?.statusCode == 401) {
      _onSessionExpired?.call();
    }
    return handler.next(err);
  }
}
