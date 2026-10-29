// Purpose: Domain entity representing a persistent, user-specific vocabulary entry.
// Architecture: client/lib/features/library/domain/vocab_entry.dart

/// Provenance of the personal definition: authored directly by the learner,
/// or synthesized by the Socratic tutor from learner statements and approved.
enum PersonalDefOrigin {
  userWritten('user_written'),
  userApprovedAiEdit('user_approved_ai_edit');

  final String value;
  const PersonalDefOrigin(this.value);

  static PersonalDefOrigin fromString(String val) {
    if (val == 'user_approved_ai_edit') {
      return PersonalDefOrigin.userApprovedAiEdit;
    }
    return PersonalDefOrigin.userWritten;
  }
}

/// Comprehension alignment indicator assessed during Socratic reflection.
enum UnderstandingFlag {
  ok('ok'),
  needsReview('needs_review');

  final String value;
  const UnderstandingFlag(this.value);

  static UnderstandingFlag fromString(String val) {
    if (val == 'needs_review') {
      return UnderstandingFlag.needsReview;
    }
    return UnderstandingFlag.ok;
  }
}

/// Immutable vocabulary entry entity stored in PostgreSQL and cached in SQLite.
class VocabEntry {
  final String id;
  final String userId;
  final String headword;
  final String? partOfSpeech;
  final String? phonetic;
  final String officialDefinition;
  final String personalDefinition;
  final PersonalDefOrigin definitionOrigin;
  final UnderstandingFlag understandingFlag;
  final String? discrepancyNote;
  final String? exampleSentence;
  final String? contextualNotes;
  final String? headwordKey;
  final String? senseKey;
  final String? senseLabel;
  final String? snapshotId;
  final String? originSessionId;
  final DateTime? nextReviewAt;
  final int intervalDays;
  final int repetitions;
  final double easeFactor;
  final DateTime createdAt;
  final DateTime updatedAt;

  const VocabEntry({
    required this.id,
    required this.userId,
    required this.headword,
    this.partOfSpeech,
    this.phonetic,
    required this.officialDefinition,
    required this.personalDefinition,
    required this.definitionOrigin,
    required this.understandingFlag,
    this.discrepancyNote,
    this.exampleSentence,
    this.contextualNotes,
    this.headwordKey,
    this.senseKey,
    this.senseLabel,
    this.snapshotId,
    this.originSessionId,
    this.nextReviewAt,
    this.intervalDays = 1,
    this.repetitions = 0,
    this.easeFactor = 2.5,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Factory constructor to parse from backend REST JSON payload.
  factory VocabEntry.fromJson(Map<String, dynamic> json) {
    return VocabEntry(
      id: json['id'] as String,
      userId: json['user_id'] as String? ?? '',
      headword: json['word_text'] as String? ?? json['headword'] as String? ?? '',
      partOfSpeech: json['part_of_speech'] as String?,
      phonetic: json['phonetic'] as String?,
      officialDefinition: json['official_definition'] as String? ?? '',
      personalDefinition: json['personal_definition'] as String? ?? '',
      definitionOrigin: PersonalDefOrigin.fromString(
        json['personal_def_origin'] as String? ??
            json['definition_origin'] as String? ??
            'user_written',
      ),
      understandingFlag: UnderstandingFlag.fromString(
        json['understanding_flag'] as String? ?? 'ok',
      ),
      discrepancyNote: json['discrepancy_note'] as String?,
      exampleSentence: json['example_sentence'] as String?,
      contextualNotes: json['contextual_notes'] as String?,
      headwordKey: json['headword_key'] as String?,
      senseKey: json['sense_key'] as String?,
      senseLabel: json['sense_label'] as String?,
      snapshotId: json['snapshot_id'] as String?,
      originSessionId: json['origin_session_id'] as String?,
      nextReviewAt: json['next_review_at'] != null
          ? DateTime.tryParse(json['next_review_at'] as String)
          : null,
      intervalDays: json['interval_days'] as int? ?? 1,
      repetitions: json['repetitions'] as int? ?? 0,
      easeFactor: (json['ease_factor'] as num?)?.toDouble() ?? 2.5,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  /// Serializes entity to REST JSON payload.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'word_text': headword,
      'headword': headword,
      'part_of_speech': partOfSpeech,
      'phonetic': phonetic,
      'official_definition': officialDefinition,
      'personal_definition': personalDefinition,
      'personal_def_origin': definitionOrigin.value,
      'understanding_flag': understandingFlag.value,
      'discrepancy_note': discrepancyNote,
      'example_sentence': exampleSentence,
      'contextual_notes': contextualNotes,
      'headword_key': headwordKey,
      'sense_key': senseKey,
      'sense_label': senseLabel,
      'snapshot_id': snapshotId,
      'origin_session_id': originSessionId,
      'next_review_at': nextReviewAt?.toIso8601String(),
      'interval_days': intervalDays,
      'repetitions': repetitions,
      'ease_factor': easeFactor,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  /// Factory constructor to parse from local SQLite table row (`cached_vocab_entries`).
  factory VocabEntry.fromMap(Map<String, dynamic> map) {
    return VocabEntry(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      headword: map['headword'] as String,
      partOfSpeech: map['part_of_speech'] as String?,
      phonetic: map['phonetic'] as String?,
      officialDefinition: map['official_definition'] as String,
      personalDefinition: map['personal_definition'] as String,
      definitionOrigin: PersonalDefOrigin.fromString(
        map['definition_origin'] as String? ?? 'user_written',
      ),
      understandingFlag: UnderstandingFlag.fromString(
        map['understanding_flag'] as String? ?? 'ok',
      ),
      discrepancyNote: map['discrepancy_note'] as String?,
      nextReviewAt: map['next_review_at'] != null
          ? DateTime.tryParse(map['next_review_at'] as String)
          : null,
      intervalDays: map['interval_days'] as int? ?? 1,
      repetitions: map['repetitions'] as int? ?? 0,
      easeFactor: (map['ease_factor'] as num?)?.toDouble() ?? 2.5,
      createdAt: DateTime.tryParse(map['created_at'] as String? ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(map['updated_at'] as String? ?? '') ?? DateTime.now(),
    );
  }

  /// Serializes entity to SQLite row map for `cached_vocab_entries`.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'headword': headword,
      'part_of_speech': partOfSpeech,
      'phonetic': phonetic,
      'official_definition': officialDefinition,
      'personal_definition': personalDefinition,
      'definition_origin': definitionOrigin.value,
      'understanding_flag': understandingFlag.value,
      'discrepancy_note': discrepancyNote,
      'next_review_at': nextReviewAt?.toIso8601String(),
      'interval_days': intervalDays,
      'repetitions': repetitions,
      'ease_factor': easeFactor,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  /// Creates a copy of the entry with specified fields modified.
  VocabEntry copyWith({
    String? id,
    String? userId,
    String? headword,
    String? partOfSpeech,
    String? phonetic,
    String? officialDefinition,
    String? personalDefinition,
    PersonalDefOrigin? definitionOrigin,
    UnderstandingFlag? understandingFlag,
    String? discrepancyNote,
    String? exampleSentence,
    String? contextualNotes,
    String? headwordKey,
    String? senseKey,
    String? senseLabel,
    String? snapshotId,
    String? originSessionId,
    DateTime? nextReviewAt,
    int? intervalDays,
    int? repetitions,
    double? easeFactor,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return VocabEntry(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      headword: headword ?? this.headword,
      partOfSpeech: partOfSpeech ?? this.partOfSpeech,
      phonetic: phonetic ?? this.phonetic,
      officialDefinition: officialDefinition ?? this.officialDefinition,
      personalDefinition: personalDefinition ?? this.personalDefinition,
      definitionOrigin: definitionOrigin ?? this.definitionOrigin,
      understandingFlag: understandingFlag ?? this.understandingFlag,
      discrepancyNote: discrepancyNote ?? this.discrepancyNote,
      exampleSentence: exampleSentence ?? this.exampleSentence,
      contextualNotes: contextualNotes ?? this.contextualNotes,
      headwordKey: headwordKey ?? this.headwordKey,
      senseKey: senseKey ?? this.senseKey,
      senseLabel: senseLabel ?? this.senseLabel,
      snapshotId: snapshotId ?? this.snapshotId,
      originSessionId: originSessionId ?? this.originSessionId,
      nextReviewAt: nextReviewAt ?? this.nextReviewAt,
      intervalDays: intervalDays ?? this.intervalDays,
      repetitions: repetitions ?? this.repetitions,
      easeFactor: easeFactor ?? this.easeFactor,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VocabEntry &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          userId == other.userId &&
          headword == other.headword &&
          personalDefinition == other.personalDefinition &&
          understandingFlag == other.understandingFlag &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode =>
      id.hashCode ^
      userId.hashCode ^
      headword.hashCode ^
      personalDefinition.hashCode ^
      understandingFlag.hashCode ^
      updatedAt.hashCode;
}
