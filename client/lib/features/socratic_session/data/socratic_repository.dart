// Purpose: Network data repository contract and implementation for Socratic sessions, SSE streaming, and commit transactions.
// Architecture: client/lib/features/socratic_session/data/socratic_repository.dart

import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/endpoints.dart';
import '../../../core/network/failure.dart';
import '../domain/socratic_models.dart';

typedef SessionHistoryResult = ({
  SocraticSession session,
  List<SocraticMessage> messages,
});

/// Abstract contract for Socratic session network operations and real-time streaming.
abstract class SocraticRepository {
  /// Fetches session metadata and monotonically ordered message turns.
  Future<SessionHistoryResult> getSession(String sessionId);

  /// Dispatches a user message and streams assistant tokens over SSE.
  Stream<StreamTokenEvent> sendMessageStream(String sessionId, String content);

  /// Transitions session status to abandoned.
  Future<SocraticSession> abandonSession(String sessionId);

  /// Resumes an abandoned session.
  Future<SocraticSession> resumeSession(String sessionId);

  /// Requests AI synthesis and draft definition based on user dialogue turns.
  Future<CommitDraft> getCommitDraft(String sessionId);

  /// Atomically commits personal definition into the user's vocabulary library.
  Future<CommitResult> commitSession({
    required String sessionId,
    required String personalDefinition,
    String? exampleSentence,
    String? contextualNotes,
    String? selectedSenseKey,
    String understandingFlag = 'ok',
  });
}

/// Concrete implementation of SocraticRepository communicating with the Go backend via Dio.
class SocraticRepositoryImpl implements SocraticRepository {
  final Dio _dio;

  SocraticRepositoryImpl(this._dio);

  @override
  Future<SessionHistoryResult> getSession(String sessionId) async {
    try {
      final response = await _dio.get(Endpoints.sessionDetail(sessionId));
      final data = response.data as Map<String, dynamic>;

      final session = SocraticSession.fromJson(
        data['session'] as Map<String, dynamic>,
      );

      final rawMessages = data['messages'] as List<dynamic>? ?? const [];
      final messages = rawMessages
          .map((e) => SocraticMessage.fromJson(e as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => a.seq.compareTo(b.seq)); // Monotonic sequential order

      return (session: session, messages: messages);
    } on DioException catch (e) {
      throw mapDioExceptionToFailure(e);
    }
  }

  @override
  Stream<StreamTokenEvent> sendMessageStream(
    String sessionId,
    String content,
  ) async* {
    ResponseBody? responseBody;
    try {
      final response = await _dio.post<ResponseBody>(
        Endpoints.sessionMessages(sessionId),
        data: {'content': content.trim()},
        options: Options(
          responseType: ResponseType.stream,
          headers: {
            'Accept': 'text/event-stream',
            'Cache-Control': 'no-cache',
          },
        ),
      );

      responseBody = response.data;
      if (responseBody == null) {
        throw const ServerFailure('Empty response stream from server', 500);
      }
    } on DioException catch (e) {
      throw mapDioExceptionToFailure(e);
    }

    // Parse W3C SSE event stream with line splitting
    String currentEvent = 'token';
    final linesStream = utf8.decoder
        .bind(responseBody.stream)
        .transform(const LineSplitter());

    await for (final line in linesStream) {
      if (line.startsWith('event:')) {
        currentEvent = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        final dataString = line.substring(5).trim();
        if (dataString.isNotEmpty) {
          try {
            final jsonMap = jsonDecode(dataString) as Map<String, dynamic>;
            final event = StreamTokenEvent.fromJson(jsonMap);
            yield event;

            if (event.isDone || currentEvent == 'done') {
              return;
            }
          } catch (_) {
            // Ignore malformed intermediate frames
          }
        }
      }
    }
  }

  @override
  Future<SocraticSession> abandonSession(String sessionId) async {
    try {
      final response = await _dio.post(Endpoints.sessionAbandon(sessionId));
      final data = response.data as Map<String, dynamic>;
      final sessionJson = data['session'] as Map<String, dynamic>? ?? data;
      return SocraticSession.fromJson(sessionJson);
    } on DioException catch (e) {
      throw mapDioExceptionToFailure(e);
    }
  }

  @override
  Future<SocraticSession> resumeSession(String sessionId) async {
    try {
      final response = await _dio.post(Endpoints.sessionResume(sessionId));
      final data = response.data as Map<String, dynamic>;
      final sessionJson = data['session'] as Map<String, dynamic>? ?? data;
      return SocraticSession.fromJson(sessionJson);
    } on DioException catch (e) {
      throw mapDioExceptionToFailure(e);
    }
  }

  @override
  Future<CommitDraft> getCommitDraft(String sessionId) async {
    try {
      final response = await _dio.post(Endpoints.commitDraft(sessionId));
      final data = response.data as Map<String, dynamic>;
      return CommitDraft.fromJson(data);
    } on DioException catch (e) {
      throw mapDioExceptionToFailure(e);
    }
  }

  @override
  Future<CommitResult> commitSession({
    required String sessionId,
    required String personalDefinition,
    String? exampleSentence,
    String? contextualNotes,
    String? selectedSenseKey,
    String understandingFlag = 'ok',
  }) async {
    try {
      final response = await _dio.post(
        Endpoints.commit(sessionId),
        data: {
          'personal_definition': personalDefinition.trim(),
          'personal_def_origin': 'user_written',
          if (exampleSentence != null)
            'example_sentence': exampleSentence.trim(),
          if (contextualNotes != null)
            'contextual_notes': contextualNotes.trim(),
          if (selectedSenseKey != null) 'sense_key': selectedSenseKey.trim(),
          'understanding_flag': understandingFlag,
        },
      );

      final data = response.data as Map<String, dynamic>;
      return CommitResult.fromJson(data);
    } on DioException catch (e) {
      throw mapDioExceptionToFailure(e);
    }
  }
}

/// Central Riverpod provider exposing the SocraticRepository contract.
final socraticRepositoryProvider = Provider<SocraticRepository>((ref) {
  final dio = ref.watch(apiClientProvider);
  return SocraticRepositoryImpl(dio);
});
