// Purpose: Network data repository contract and implementation for lexical lookup and session creation.
// Architecture: client/lib/features/capture/data/capture_repository.dart

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/endpoints.dart';
import '../domain/capture_models.dart';

/// Abstract contract decoupling capture network operations from presentation.
abstract class CaptureRepository {
  /// Fetches an immutable dictionary snapshot and senses for a queried word.
  Future<LookupResult> lookupWord(String word);

  /// Initiates or idempotently resumes an active Socratic learning session.
  Future<StartSessionResult> startSession({
    required String wordText,
    String? contextNote,
    String? selectedSenseKey,
  });
}

/// Concrete implementation of CaptureRepository communicating with the Go backend via Dio.
class CaptureRepositoryImpl implements CaptureRepository {
  final Dio _dio;

  CaptureRepositoryImpl(this._dio);

  @override
  Future<LookupResult> lookupWord(String word) async {
    try {
      final response = await _dio.get(
        Endpoints.lookup,
        queryParameters: {'word': word.trim().toLowerCase()},
      );

      final data = response.data as Map<String, dynamic>;
      return LookupResult.fromJson(data);
    } on DioException catch (e) {
      throw mapDioExceptionToFailure(e);
    }
  }

  @override
  Future<StartSessionResult> startSession({
    required String wordText,
    String? contextNote,
    String? selectedSenseKey,
  }) async {
    try {
      final payload = <String, dynamic>{
        'word_text': wordText.trim(),
      };
      if (contextNote != null && contextNote.trim().isNotEmpty) {
        payload['context_note'] = contextNote.trim();
      }
      if (selectedSenseKey != null && selectedSenseKey.trim().isNotEmpty) {
        payload['selected_sense_key'] = selectedSenseKey.trim();
      }

      final response = await _dio.post(
        Endpoints.sessions,
        data: payload,
      );

      final data = response.data as Map<String, dynamic>;
      return StartSessionResult.fromJson(data);
    } on DioException catch (e) {
      throw mapDioExceptionToFailure(e);
    }
  }
}

/// Central Riverpod provider exposing the CaptureRepository contract.
final captureRepositoryProvider = Provider<CaptureRepository>((ref) {
  final dio = ref.watch(apiClientProvider);
  return CaptureRepositoryImpl(dio);
});
