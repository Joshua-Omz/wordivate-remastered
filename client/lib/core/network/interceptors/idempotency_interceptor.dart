import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

/// Interceptor that guarantees mutating requests (especially commits)
/// carry a unique UUID v4 in the `Idempotency-Key` header.
class IdempotencyInterceptor extends Interceptor {
  final Uuid _uuid = const Uuid();

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    // Only generate an idempotency key if the method is mutating (POST, PUT, PATCH)
    // and the endpoint is a commit or create operation that does not already specify one.
    final bool isMutating = options.method == 'POST' ||
        options.method == 'PUT' ||
        options.method == 'PATCH';

    if (isMutating && options.path.contains('/commit')) {
      if (!options.headers.containsKey('Idempotency-Key')) {
        options.headers['Idempotency-Key'] = _uuid.v4();
      }
    }

    return handler.next(options);
  }
}
