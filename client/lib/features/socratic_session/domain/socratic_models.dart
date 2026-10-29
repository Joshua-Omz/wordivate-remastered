// Purpose: Immutable domain models representing Socratic sessions, ordered messages, SSE stream events, and commit drafts.
// Architecture: client/lib/features/socratic_session/domain/socratic_models.dart

/// SocraticSession encapsulates metadata and state of an interactive learning session.
class SocraticSession {
  final String id;
  final String userId;
  final String wordText;
  final String headwordKey;
  final String status;
  final String? contextNote;
  final String? snapshotId;
  final String promptVersion;
  final String? modelId;
  final DateTime createdAt;
  final DateTime lastActiveAt;
  final DateTime? endedAt;

  const SocraticSession({
    required this.id,
    required this.userId,
    required this.wordText,
    required this.headwordKey,
    required this.status,
    this.contextNote,
    this.snapshotId,
    required this.promptVersion,
    this.modelId,
    required this.createdAt,
    required this.lastActiveAt,
    this.endedAt,
  });

  bool get isActive => status == 'active';
  bool get isCommitted => status == 'committed';
  bool get isAbandoned => status == 'abandoned';

  factory SocraticSession.fromJson(Map<String, dynamic> json) {
    return SocraticSession(
      id: json['id'] as String? ?? '',
      userId: json['user_id'] as String? ?? '',
      wordText: json['word_text'] as String? ?? '',
      headwordKey: json['headword_key'] as String? ?? '',
      status: json['status'] as String? ?? 'active',
      contextNote: json['context_note'] as String?,
      snapshotId: json['snapshot_id'] as String?,
      promptVersion: json['prompt_version'] as String? ?? 'v1.0',
      modelId: json['model_id'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
      lastActiveAt: json['last_active_at'] != null
          ? DateTime.tryParse(json['last_active_at'] as String) ?? DateTime.now()
          : DateTime.now(),
      endedAt: json['ended_at'] != null
          ? DateTime.tryParse(json['ended_at'] as String)
          : null,
    );
  }
}

/// SocraticMessage represents an immutable turn in the dialogue sorted monotonically by seq.
class SocraticMessage {
  final String id;
  final String sessionId;
  final int seq;
  final String role; // 'user' | 'assistant'
  final String content;
  final int? tokenCount;
  final DateTime createdAt;

  const SocraticMessage({
    required this.id,
    required this.sessionId,
    required this.seq,
    required this.role,
    required this.content,
    this.tokenCount,
    required this.createdAt,
  });

  bool get isUser => role == 'user';
  bool get isAssistant => role == 'assistant';

  factory SocraticMessage.fromJson(Map<String, dynamic> json) {
    return SocraticMessage(
      id: json['id'] as String? ?? '',
      sessionId: json['session_id'] as String? ?? '',
      seq: (json['seq'] as num?)?.toInt() ?? 0,
      role: json['role'] as String? ?? 'assistant',
      content: json['content'] as String? ?? '',
      tokenCount: (json['token_count'] as num?)?.toInt(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

/// StreamTokenEvent represents an SSE event payload streamed from the backend.
class StreamTokenEvent {
  final String type; // 'token' | 'done' | 'error'
  final String? token;
  final int? seq;
  final bool done;
  final int? tokenCount;
  final String? error;

  const StreamTokenEvent({
    required this.type,
    this.token,
    this.seq,
    this.done = false,
    this.tokenCount,
    this.error,
  });

  bool get isToken => type == 'token';
  bool get isDone => type == 'done';
  bool get isError => type == 'error';

  factory StreamTokenEvent.fromJson(Map<String, dynamic> json) {
    return StreamTokenEvent(
      type: json['type'] as String? ?? 'token',
      token: json['token'] as String?,
      seq: (json['seq'] as num?)?.toInt(),
      done: json['done'] as bool? ?? false,
      tokenCount: (json['token_count'] as num?)?.toInt(),
      error: json['error'] as String?,
    );
  }
}

/// CommitDraft represents AI synthesis of user statements ahead of library commit.
class CommitDraft {
  final String verdict; // 'sufficient' | 'partial' | 'inaccurate'
  final String reasoning;
  final String candidatePersonalDefinition;
  final String? candidateExampleSentence;
  final String? contextualNotes;
  final String? discrepancyNote;
  final String promptVersion;

  const CommitDraft({
    required this.verdict,
    required this.reasoning,
    required this.candidatePersonalDefinition,
    this.candidateExampleSentence,
    this.contextualNotes,
    this.discrepancyNote,
    required this.promptVersion,
  });

  bool get isSufficient => verdict == 'sufficient';
  bool get isNeedsReview => verdict != 'sufficient';

  factory CommitDraft.fromJson(Map<String, dynamic> json) {
    return CommitDraft(
      verdict: json['verdict'] as String? ?? 'sufficient',
      reasoning: json['reasoning'] as String? ?? '',
      candidatePersonalDefinition:
          json['candidate_personal_definition'] as String? ?? '',
      candidateExampleSentence: json['candidate_example_sentence'] as String?,
      contextualNotes: json['contextual_notes'] as String?,
      discrepancyNote: json['discrepancy_note'] as String?,
      promptVersion: json['prompt_version'] as String? ?? 'v1.0',
    );
  }
}

/// CommitResult represents the persisted vocabulary entry resulting from a commit.
class CommitResult {
  final String entryId;
  final String wordText;
  final String officialDefinition;
  final String personalDefinition;
  final String understandingFlag;
  final String? discrepancyNote;
  final bool isDuplicate;

  const CommitResult({
    required this.entryId,
    required this.wordText,
    required this.officialDefinition,
    required this.personalDefinition,
    required this.understandingFlag,
    this.discrepancyNote,
    this.isDuplicate = false,
  });

  factory CommitResult.fromJson(Map<String, dynamic> json) {
    final entry = json['entry'] as Map<String, dynamic>? ?? {};
    return CommitResult(
      entryId: entry['id'] as String? ?? '',
      wordText: entry['word_text'] as String? ?? '',
      officialDefinition: entry['official_definition'] as String? ?? '',
      personalDefinition: entry['personal_definition'] as String? ?? '',
      understandingFlag: entry['understanding_flag'] as String? ?? 'ok',
      discrepancyNote: entry['discrepancy_note'] as String?,
      isDuplicate: json['is_duplicate'] as bool? ?? false,
    );
  }
}
