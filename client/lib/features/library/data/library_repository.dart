// Purpose: Network data repository contract and implementation for vocabulary library endpoints.
// Architecture: client/lib/features/library/data/library_repository.dart

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/endpoints.dart';
import '../domain/entry_detail.dart';
import '../domain/vocab_entry.dart';

/// Abstract contract decoupling library network operations from UI notifiers.
abstract class LibraryRepository {
  /// Queries vocabulary entries from the remote Go backend with optional query filters.
  Future<List<VocabEntry>> listEntries({
    String? query,
    String? partOfSpeech,
    UnderstandingFlag? understandingFlag,
    int limit = 50,
    int offset = 0,
  });

  /// Fetches complete aggregate detail for a word, including revisions and chat history.
  Future<EntryDetail> getEntryDetail(String id);

  /// Mutates personal fields of an existing vocabulary entry, triggering a server audit revision.
  Future<VocabEntry> updateEntry(
    String id, {
    String? personalDefinition,
    String? exampleSentence,
    String? contextualNotes,
    UnderstandingFlag? understandingFlag,
    String? discrepancyNote,
  });

  /// Permanently deletes a vocabulary entry and its associated audit records.
  Future<void> deleteEntry(String id);
}

/// Concrete implementation of LibraryRepository communicating with the Go backend via Dio.
class LibraryRepositoryImpl implements LibraryRepository {
  final Dio _dio;

  LibraryRepositoryImpl(this._dio);

  @override
  Future<List<VocabEntry>> listEntries({
    String? query,
    String? partOfSpeech,
    UnderstandingFlag? understandingFlag,
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final queryParams = <String, dynamic>{
        'limit': limit,
        'offset': offset,
      };

      if (query != null && query.trim().isNotEmpty) {
        queryParams['q'] = query.trim();
      }
      if (partOfSpeech != null && partOfSpeech.trim().isNotEmpty) {
        queryParams['pos'] = partOfSpeech.trim();
      }
      if (understandingFlag != null) {
        queryParams['flag'] = understandingFlag.value;
      }

      final response = await _dio.get(
        Endpoints.words,
        queryParameters: queryParams,
      );

      final data = response.data;
      if (data is List) {
        return data
            .map((item) => VocabEntry.fromJson(item as Map<String, dynamic>))
            .toList();
      }
      return [];
    } on DioException catch (e) {
      throw mapDioExceptionToFailure(e);
    }
  }

  @override
  Future<EntryDetail> getEntryDetail(String id) async {
    try {
      final response = await _dio.get(Endpoints.wordDetail(id));
      final data = response.data as Map<String, dynamic>;
      return EntryDetail.fromJson(data);
    } on DioException catch (e) {
      throw mapDioExceptionToFailure(e);
    }
  }

  @override
  Future<VocabEntry> updateEntry(
    String id, {
    String? personalDefinition,
    String? exampleSentence,
    String? contextualNotes,
    UnderstandingFlag? understandingFlag,
    String? discrepancyNote,
  }) async {
    try {
      final payload = <String, dynamic>{};
      if (personalDefinition != null) {
        payload['personal_definition'] = personalDefinition;
      }
      if (exampleSentence != null) {
        payload['example_sentence'] = exampleSentence;
      }
      if (contextualNotes != null) {
        payload['contextual_notes'] = contextualNotes;
      }
      if (understandingFlag != null) {
        payload['understanding_flag'] = understandingFlag.value;
      }
      if (discrepancyNote != null) {
        payload['discrepancy_note'] = discrepancyNote;
      }

      final response = await _dio.patch(
        Endpoints.wordDetail(id),
        data: payload,
      );

      final data = response.data as Map<String, dynamic>;
      return VocabEntry.fromJson(data);
    } on DioException catch (e) {
      throw mapDioExceptionToFailure(e);
    }
  }

  @override
  Future<void> deleteEntry(String id) async {
    try {
      await _dio.delete(Endpoints.wordDetail(id));
    } on DioException catch (e) {
      throw mapDioExceptionToFailure(e);
    }
  }
}

/// Central Riverpod provider exposing the LibraryRepository contract.
final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  final dio = ref.watch(apiClientProvider);
  return LibraryRepositoryImpl(dio);
});
