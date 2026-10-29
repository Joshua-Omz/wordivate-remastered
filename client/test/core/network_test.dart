import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wordivate/core/network/api_client.dart';
import 'package:wordivate/core/network/endpoints.dart';
import 'package:wordivate/core/network/failure.dart';
import 'package:wordivate/core/network/interceptors/idempotency_interceptor.dart';

void main() {
  group('Network & Endpoints Test Suite', () {
    test('Endpoints constructs valid URL paths', () {
      expect(Endpoints.login, '/auth/login');
      expect(Endpoints.register, '/auth/register');
      expect(Endpoints.lookup, '/words/lookup');
      expect(Endpoints.sessionDetail('123'), '/sessions/123');
      expect(Endpoints.sessionMessages('123'), '/sessions/123/messages');
      expect(Endpoints.sessionAbandon('123'), '/sessions/123/abandon');
      expect(Endpoints.sessionResume('123'), '/sessions/123/resume');
      expect(Endpoints.commitDraft('123'), '/sessions/123/commit-draft');
      expect(Endpoints.commit('123'), '/sessions/123/commit');
      expect(Endpoints.wordDetail('456'), '/words/456');
      expect(Endpoints.recallDue, '/recall/due');
      expect(Endpoints.recallReviews, '/recall/reviews');
    });

    test('mapDioExceptionToFailure accurately classifies errors', () {
      final reqOptions = RequestOptions(path: '/test');

      // 1. Connection Timeout -> NetworkFailure
      final timeoutErr = DioException(
        requestOptions: reqOptions,
        type: DioExceptionType.connectionTimeout,
      );
      expect(mapDioExceptionToFailure(timeoutErr), isA<NetworkFailure>());

      // 2. 401 Unauthorized -> AuthFailure
      final authErr = DioException(
        requestOptions: reqOptions,
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: reqOptions,
          statusCode: 401,
          data: {'error': 'token expired'},
        ),
      );
      final authFailure = mapDioExceptionToFailure(authErr);
      expect(authFailure, isA<AuthFailure>());
      expect(authFailure.message, 'token expired');

      // 3. 404 Not Found -> NotFoundFailure
      final notFoundErr = DioException(
        requestOptions: reqOptions,
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: reqOptions,
          statusCode: 404,
          data: {'error': 'session not found'},
        ),
      );
      expect(mapDioExceptionToFailure(notFoundErr), isA<NotFoundFailure>());

      // 4. 422 Unprocessable Entity -> ValidationFailure
      final validationErr = DioException(
        requestOptions: reqOptions,
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: reqOptions,
          statusCode: 422,
          data: {'error': 'invalid input'},
        ),
      );
      expect(mapDioExceptionToFailure(validationErr), isA<ValidationFailure>());

      // 5. 500 Internal Server Error -> ServerFailure
      final serverErr = DioException(
        requestOptions: reqOptions,
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: reqOptions,
          statusCode: 500,
          data: {'error': 'internal crash'},
        ),
      );
      expect(mapDioExceptionToFailure(serverErr), isA<ServerFailure>());
    });

    test('IdempotencyInterceptor generates Idempotency-Key for commit requests', () {
      final interceptor = IdempotencyInterceptor();
      final options = RequestOptions(
        path: '/sessions/test-id/commit',
        method: 'POST',
      );

      final handler = RequestInterceptorHandler();
      interceptor.onRequest(options, handler);

      expect(options.headers.containsKey('Idempotency-Key'), isTrue);
      expect(options.headers['Idempotency-Key'], isNotEmpty);
    });

    test('IdempotencyInterceptor skips GET read requests', () {
      final interceptor = IdempotencyInterceptor();
      final options = RequestOptions(
        path: '/sessions/test-id',
        method: 'GET',
      );

      final handler = RequestInterceptorHandler();
      interceptor.onRequest(options, handler);

      expect(options.headers.containsKey('Idempotency-Key'), isFalse);
    });
  });
}
