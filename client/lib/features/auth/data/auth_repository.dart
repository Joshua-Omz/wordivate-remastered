import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/endpoints.dart';
import '../../../core/network/interceptors/auth_interceptor.dart';
import '../domain/user.dart';

typedef AuthResult = ({User user, String token});

/// Abstract contract decoupling authentication network operations
/// and token persistence from UI presentation.
abstract class AuthRepository {
  Future<AuthResult> login({
    required String email,
    required String password,
  });

  Future<AuthResult> register({
    required String email,
    required String password,
  });

  Future<void> logout();

  Future<AuthResult?> checkAuthStatus();

  Future<String?> getToken();
}

/// Concrete implementation of AuthRepository communicating with the Go backend
/// via Dio and persisting session tokens in encrypted platform storage.
class AuthRepositoryImpl implements AuthRepository {
  final Dio _dio;
  final FlutterSecureStorage _storage;

  static const String _userIdKey = 'wordivate_user_id';
  static const String _userEmailKey = 'wordivate_user_email';
  static const String _expiresAtKey = 'wordivate_expires_at';

  AuthRepositoryImpl({
    required Dio dio,
    required FlutterSecureStorage storage,
  })  : _dio = dio,
        _storage = storage;

  @override
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _dio.post(
        Endpoints.login,
        data: {
          'email': email.trim().toLowerCase(),
          'password': password,
        },
      );

      final data = response.data as Map<String, dynamic>;
      final String token = data['token'] as String;
      final user = User.fromJson(data);

      await _persistSession(token, user);
      return (user: user, token: token);
    } on DioException catch (e) {
      throw mapDioExceptionToFailure(e);
    }
  }

  @override
  Future<AuthResult> register({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _dio.post(
        Endpoints.register,
        data: {
          'email': email.trim().toLowerCase(),
          'password': password,
        },
      );

      final data = response.data as Map<String, dynamic>;
      final String token = data['token'] as String;
      final user = User.fromJson(data);

      await _persistSession(token, user);
      return (user: user, token: token);
    } on DioException catch (e) {
      throw mapDioExceptionToFailure(e);
    }
  }

  @override
  Future<void> logout() async {
    try {
      await _storage.delete(key: AuthInterceptor.tokenKey);
      await _storage.delete(key: _userIdKey);
      await _storage.delete(key: _userEmailKey);
      await _storage.delete(key: _expiresAtKey);
    } catch (_) {
      // Ignore storage cleanup errors on logout
    }
  }

  @override
  Future<AuthResult?> checkAuthStatus() async {
    try {
      final token = await _storage.read(key: AuthInterceptor.tokenKey);
      final userId = await _storage.read(key: _userIdKey);
      final email = await _storage.read(key: _userEmailKey);
      final expiresAtStr = await _storage.read(key: _expiresAtKey);

      if (token == null || userId == null || email == null) {
        return null;
      }

      final expiresAt = expiresAtStr != null ? DateTime.tryParse(expiresAtStr) : null;
      if (expiresAt != null && expiresAt.isBefore(DateTime.now())) {
        await logout();
        return null;
      }

      final user = User(
        id: userId,
        email: email,
        expiresAt: expiresAt,
      );

      return (user: user, token: token);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> getToken() async {
    try {
      return await _storage.read(key: AuthInterceptor.tokenKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> _persistSession(String token, User user) async {
    await _storage.write(key: AuthInterceptor.tokenKey, value: token);
    await _storage.write(key: _userIdKey, value: user.id);
    await _storage.write(key: _userEmailKey, value: user.email);
    if (user.expiresAt != null) {
      await _storage.write(
        key: _expiresAtKey,
        value: user.expiresAt!.toIso8601String(),
      );
    }
  }
}

/// Riverpod provider exposing the AuthRepository contract.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final dio = ref.watch(apiClientProvider);
  final storage = ref.watch(secureStorageProvider);

  return AuthRepositoryImpl(
    dio: dio,
    storage: storage,
  );
});
