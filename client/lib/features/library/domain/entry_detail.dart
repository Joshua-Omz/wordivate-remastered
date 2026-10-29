// Purpose: Domain entities for detailed vocabulary inspection, audit revisions, and Socratic origins.
// Architecture: client/lib/features/library/domain/entry_detail.dart

import 'vocab_entry.dart';

/// Represents an immutable audit revision of user edits made to a vocabulary entry.
class EntryRevision {
  final String id;
  final String entryId;
  final int revNo;
  final Map<String, dynamic> changes;
  final DateTime changedAt;

  const EntryRevision({
    required this.id,
    required this.entryId,
    required this.revNo,
    required this.changes,
    required this.changedAt,
  });

  factory EntryRevision.fromJson(Map<String, dynamic> json) {
    return EntryRevision(
      id: json['id'] as String,
      entryId: json['entry_id'] as String,
      revNo: json['rev_no'] as int? ?? 1,
      changes: (json['changes'] as Map<String, dynamic>?) ?? {},
      changedAt: json['changed_at'] != null
          ? DateTime.tryParse(json['changed_at'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

/// Conversational message turn preserved from the Socratic dialogue that spawned the word.
class HistoryMessage {
  final int seq;
  final String role;
  final String content;
  final DateTime createdAt;

  const HistoryMessage({
    required this.seq,
    required this.role,
    required this.content,
    required this.createdAt,
  });

  factory HistoryMessage.fromJson(Map<String, dynamic> json) {
    return HistoryMessage(
      seq: json['seq'] as int? ?? 0,
      role: json['role'] as String? ?? 'user',
      content: json['content'] as String? ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

/// Metadata identifying the historical learning session where this word was captured and clarified.
class OriginSessionInfo {
  final String sessionId;
  final String wordText;
  final DateTime startedAt;
  final DateTime endedAt;

  const OriginSessionInfo({
    required this.sessionId,
    required this.wordText,
    required this.startedAt,
    required this.endedAt,
  });

  factory OriginSessionInfo.fromJson(Map<String, dynamic> json) {
    return OriginSessionInfo(
      sessionId: json['session_id'] as String? ?? '',
      wordText: json['word_text'] as String? ?? '',
      startedAt: json['started_at'] != null
          ? DateTime.tryParse(json['started_at'] as String) ?? DateTime.now()
          : DateTime.now(),
      endedAt: json['ended_at'] != null
          ? DateTime.tryParse(json['ended_at'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

/// Full aggregate detail entity returned when inspecting a word in the library.
class EntryDetail {
  final VocabEntry entry;
  final List<EntryRevision> revisions;
  final OriginSessionInfo originSession;
  final List<HistoryMessage> conversationHistory;

  const EntryDetail({
    required this.entry,
    required this.revisions,
    required this.originSession,
    required this.conversationHistory,
  });

  factory EntryDetail.fromJson(Map<String, dynamic> json) {
    return EntryDetail(
      entry: VocabEntry.fromJson(json['entry'] as Map<String, dynamic>),
      revisions: (json['revisions'] as List<dynamic>?)
              ?.map((e) => EntryRevision.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      originSession: OriginSessionInfo.fromJson(
        (json['origin_session'] as Map<String, dynamic>?) ?? {},
      ),
      conversationHistory: (json['conversation_history'] as List<dynamic>?)
              ?.map((e) => HistoryMessage.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  EntryDetail copyWith({
    VocabEntry? entry,
    List<EntryRevision>? revisions,
    OriginSessionInfo? originSession,
    List<HistoryMessage>? conversationHistory,
  }) {
    return EntryDetail(
      entry: entry ?? this.entry,
      revisions: revisions ?? this.revisions,
      originSession: originSession ?? this.originSession,
      conversationHistory: conversationHistory ?? this.conversationHistory,
    );
  }
}
