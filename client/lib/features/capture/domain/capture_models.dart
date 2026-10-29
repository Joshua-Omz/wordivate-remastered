// Purpose: Immutable domain models representing lexical lookup results and session initialization.
// Architecture: client/lib/features/capture/domain/capture_models.dart

/// SenseItem represents a distinct lexical sense extracted from a dictionary snapshot.
class SenseItem {
  final String senseKey;
  final String partOfSpeech;
  final String definition;
  final String? example;
  final List<String> synonyms;

  const SenseItem({
    required this.senseKey,
    required this.partOfSpeech,
    required this.definition,
    this.example,
    this.synonyms = const [],
  });

  factory SenseItem.fromJson(Map<String, dynamic> json) {
    return SenseItem(
      senseKey: json['sense_key'] as String? ?? '',
      partOfSpeech: json['part_of_speech'] as String? ?? '',
      definition: json['definition'] as String? ?? '',
      example: json['example'] as String?,
      synonyms: (json['synonyms'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'sense_key': senseKey,
      'part_of_speech': partOfSpeech,
      'definition': definition,
      if (example != null) 'example': example,
      'synonyms': synonyms,
    };
  }
}

/// ExistingEntrySummary captures a previous library commit for duplicate awareness.
class ExistingEntrySummary {
  final String id;
  final String senseKey;
  final String officialDefinition;
  final String personalDefinition;
  final DateTime? createdAt;

  const ExistingEntrySummary({
    required this.id,
    required this.senseKey,
    required this.officialDefinition,
    required this.personalDefinition,
    this.createdAt,
  });

  factory ExistingEntrySummary.fromJson(Map<String, dynamic> json) {
    return ExistingEntrySummary(
      id: json['id'] as String? ?? '',
      senseKey: json['sense_key'] as String? ?? '',
      officialDefinition: json['official_definition'] as String? ?? '',
      personalDefinition: json['personal_definition'] as String? ?? '',
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }
}

/// LookupResult represents the lexical definition snapshot returned by the dictionary provider.
class LookupResult {
  final String wordText;
  final String headwordKey;
  final String? phonetic;
  final String snapshotId;
  final String source;
  final List<SenseItem> senses;

  const LookupResult({
    required this.wordText,
    required this.headwordKey,
    this.phonetic,
    required this.snapshotId,
    required this.source,
    required this.senses,
  });

  factory LookupResult.fromJson(Map<String, dynamic> json) {
    final sensesList = (json['senses'] as List<dynamic>?)
            ?.map((e) => SenseItem.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];

    return LookupResult(
      wordText: json['word_text'] as String? ?? '',
      headwordKey: json['headword_key'] as String? ?? '',
      phonetic: json['phonetic'] as String?,
      snapshotId: json['snapshot_id'] as String? ?? '',
      source: json['source'] as String? ?? '',
      senses: sensesList,
    );
  }
}

/// StartSessionResult captures the initialized or resumed Socratic learning session.
class StartSessionResult {
  final String sessionId;
  final String wordText;
  final String headwordKey;
  final String status;
  final String snapshotId;
  final bool isResumed;
  final List<ExistingEntrySummary> existingEntries;
  final String promptVersion;

  const StartSessionResult({
    required this.sessionId,
    required this.wordText,
    required this.headwordKey,
    required this.status,
    required this.snapshotId,
    required this.isResumed,
    this.existingEntries = const [],
    required this.promptVersion,
  });

  factory StartSessionResult.fromJson(Map<String, dynamic> json) {
    final entriesList = (json['existing_entries'] as List<dynamic>?)
            ?.map((e) => ExistingEntrySummary.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];

    return StartSessionResult(
      sessionId: json['session_id'] as String? ?? '',
      wordText: json['word_text'] as String? ?? '',
      headwordKey: json['headword_key'] as String? ?? '',
      status: json['status'] as String? ?? 'active',
      snapshotId: json['snapshot_id'] as String? ?? '',
      isResumed: json['is_resumed'] as bool? ?? false,
      existingEntries: entriesList,
      promptVersion: json['prompt_version'] as String? ?? 'v1.0',
    );
  }
}
