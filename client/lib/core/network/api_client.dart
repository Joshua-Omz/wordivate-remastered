import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'endpoints.dart';
import 'failure.dart';
import 'interceptors/auth_interceptor.dart';
import 'interceptors/idempotency_interceptor.dart';

/// Provider for platform encrypted secure storage.
final secureStorageProvider = Provider<FlutterSecureStorage>((ref) {
  return const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );
});

/// Centralized Dio client provider configured with base timeouts and interceptor chain.
final apiClientProvider = Provider<Dio>((ref) {
  final storage = ref.watch(secureStorageProvider);

  final dio = Dio(
    BaseOptions(
      baseUrl: Endpoints.baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(seconds: 15),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ),
  );

  dio.interceptors.addAll([
    AuthInterceptor(
      storage: storage,
      onSessionExpired: () {
        // Can notify auth state change via ref if needed
      },
    ),
    IdempotencyInterceptor(),
    LogInterceptor(
      requestHeader: false,
      responseHeader: false,
      requestBody: true,
      responseBody: true,
      error: true,
    ),
  ]);

  return dio;
});

/// Helper utility to convert DioExceptions into typed domain Failures.
Failure mapDioExceptionToFailure(DioException e) {
  switch (e.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.connectionError:
      return const NetworkFailure('Connection timed out. Please check your network.');

    case DioExceptionType.badResponse:
      final statusCode = e.response?.statusCode;
      final data = e.response?.data;

      String message = 'An unexpected server error occurred.';
      if (data is Map<String, dynamic> && data.containsKey('error')) {
        message = data['error'].toString();
      }

      if (statusCode == 401) {
        return AuthFailure(message);
      } else if (statusCode == 404) {
        return NotFoundFailure(message);
      } else if (statusCode == 400 || statusCode == 422) {
        return ValidationFailure(
          message,
          details: data is Map<String, dynamic> ? data : null,
        );
      } else if (statusCode != null && statusCode >= 500) {
        return ServerFailure(message, statusCode);
      }
      return ServerFailure(message, statusCode);

    case DioExceptionType.cancel:
      return const NetworkFailure('Request was cancelled.');

    case DioExceptionType.badCertificate:
      return const NetworkFailure('Security certificate validation failed.');

    case DioExceptionType.unknown:
    default:
      return NetworkFailure(e.message ?? 'A network communication error occurred.');
  }
}
