// Purpose: Presentation screen for inspecting, editing, and auditing a single vocabulary entry.
// Architecture: client/lib/features/library/presentation/word_detail_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/status_badge.dart';
import '../application/word_detail_notifier.dart';
import '../domain/vocab_entry.dart';
import '../domain/word_detail_state.dart';

/// Screen presenting the full aggregate view of a vocabulary item.
/// Strictly enforces Cardinal Rule #1: Side-by-side, non-merged definition cards.
class WordDetailScreen extends ConsumerStatefulWidget {
  final String wordId;

  const WordDetailScreen({
    super.key,
    required this.wordId,
  });

  @override
  ConsumerState<WordDetailScreen> createState() => _WordDetailScreenState();
}

class _WordDetailScreenState extends ConsumerState<WordDetailScreen> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final detailState = ref.watch(wordDetailNotifierProvider(widget.wordId));
    final notifier =
        ref.read(wordDetailNotifierProvider(widget.wordId).notifier);

    // Listen for deletion to navigate back to Library
    ref.listen<WordDetailState>(
      wordDetailNotifierProvider(widget.wordId),
      (previous, next) {
        if (next is WordDetailDeleted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Word deleted from library')),
          );
          if (context.canPop()) {
            context.pop();
          }
        }
      },
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Word Detail'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back to library',
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline, color: AppColors.error),
            tooltip: 'Delete word',
            onPressed: () => _confirmDelete(context, notifier),
          ),
        ],
      ),
      body: SafeArea(
        child: _buildBody(context, detailState, notifier, theme, isDark),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    WordDetailState state,
    WordDetailNotifier notifier,
    ThemeData theme,
    bool isDark,
  ) {
    if (state is WordDetailLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state is WordDetailError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: AppColors.error),
              const SizedBox(height: 16),
              Text('Failed to load word details',
                  style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(
                state.message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: isDark
                      ? AppColors.darkTextMuted
                      : AppColors.lightTextMuted,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => notifier.loadDetail(),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (state is WordDetailLoaded || state is WordDetailUpdating) {
      final detail = state is WordDetailLoaded
          ? state.detail
          : (state as WordDetailUpdating).detail;
      final entry = detail.entry;
      final isNeedsReview =
          entry.understandingFlag == UnderstandingFlag.needsReview;

      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Header with Headword, POS, Phonetic, and Status Badge
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.headword,
                        style: theme.textTheme.displayMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          if (entry.partOfSpeech != null &&
                              entry.partOfSpeech!.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    AppColors.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                entry.partOfSpeech!.toLowerCase(),
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: AppColors.primaryLight,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          if (entry.phonetic != null &&
                              entry.phonetic!.isNotEmpty)
                            Text(
                              entry.phonetic!,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: isDark
                                    ? AppColors.darkTextMuted
                                    : AppColors.lightTextMuted,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                StatusBadge(
                  type: isNeedsReview
                      ? StatusBadgeType.needsReview
                      : StatusBadgeType.committed,
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Discrepancy Alert Banner if needs_review
            if (isNeedsReview && entry.discrepancyNote != null) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.warning,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Socratic Tutor Discrepancy Note',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: AppColors.warning,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            entry.discrepancyNote!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],

            // 2. CARDINAL RULE #1: Side-by-Side Official Definition Card
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: isDark
                      ? AppColors.darkSurfaceBorder
                      : AppColors.lightSurfaceBorder,
                ),
              ),
              color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.menu_book_outlined,
                          size: 20,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Official Dictionary Definition',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.darkSurfaceElevated
                                : AppColors.lightSurfaceElevated,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Immutable Snapshot',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 10,
                              color: isDark
                                  ? AppColors.darkTextMuted
                                  : AppColors.lightTextMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      entry.officialDefinition,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 3. CARDINAL RULE #1: Distinct Personal Definition Card (Never Merged)
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: AppColors.accent.withValues(alpha: 0.3),
                ),
              ),
              color: isDark
                  ? AppColors.darkSurfaceElevated
                  : AppColors.lightSurfaceElevated,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.psychology_outlined,
                          size: 22,
                          color: AppColors.accent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'My Personal Understanding',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: AppColors.accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        // Edit Button
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          tooltip: 'Edit personal understanding',
                          onPressed: () => _openEditDialog(
                            context,
                            notifier,
                            entry,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      entry.personalDefinition,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        height: 1.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          size: 14,
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.lightTextMuted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          entry.definitionOrigin ==
                                  PersonalDefOrigin.userApprovedAiEdit
                              ? 'Origin: AI Guided & User Approved'
                              : 'Origin: Learner Authored',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: isDark
                                ? AppColors.darkTextMuted
                                : AppColors.lightTextMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 4. Example Sentence & Contextual Notes Card
            if ((entry.exampleSentence != null &&
                    entry.exampleSentence!.isNotEmpty) ||
                (entry.contextualNotes != null &&
                    entry.contextualNotes!.isNotEmpty)) ...[
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: isDark
                        ? AppColors.darkSurfaceBorder
                        : AppColors.lightSurfaceBorder,
                  ),
                ),
                color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (entry.exampleSentence != null &&
                          entry.exampleSentence!.isNotEmpty) ...[
                        Text(
                          'Example in Context',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '“${entry.exampleSentence!}”',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontStyle: FontStyle.italic,
                            height: 1.4,
                          ),
                        ),
                      ],
                      if (entry.exampleSentence != null &&
                          entry.exampleSentence!.isNotEmpty &&
                          entry.contextualNotes != null &&
                          entry.contextualNotes!.isNotEmpty)
                        const Divider(height: 24),
                      if (entry.contextualNotes != null &&
                          entry.contextualNotes!.isNotEmpty) ...[
                        Text(
                          'Contextual Notes',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          entry.contextualNotes!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            height: 1.4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // 5. Memory & Spaced Repetition Retention Details Card
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: isDark
                      ? AppColors.darkSurfaceBorder
                      : AppColors.lightSurfaceBorder,
                ),
              ),
              color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Spaced Repetition Schedule',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildStatColumn('Interval', '${entry.intervalDays} days',
                            theme, isDark),
                        _buildStatColumn('Ease Factor',
                            entry.easeFactor.toStringAsFixed(2), theme, isDark),
                        _buildStatColumn('Repetitions', '${entry.repetitions}',
                            theme, isDark),
                        _buildStatColumn(
                          'Next Review',
                          entry.nextReviewAt != null
                              ? '${entry.nextReviewAt!.month}/${entry.nextReviewAt!.day}'
                              : 'Pending',
                          theme,
                          isDark,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 6. Collapsible Socratic Dialogue Transcript
            if (detail.conversationHistory.isNotEmpty) ...[
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: isDark
                        ? AppColors.darkSurfaceBorder
                        : AppColors.lightSurfaceBorder,
                  ),
                ),
                color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                child: Theme(
                  data: theme.copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    leading: const Icon(
                      Icons.forum_outlined,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      'Socratic Origin Transcript',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      '${detail.conversationHistory.length} conversational turns',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lightTextMuted,
                      ),
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Column(
                          children: [
                            for (final msg in detail.conversationHistory)
                              Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: msg.role == 'user'
                                      ? AppColors.primary.withValues(alpha: 0.1)
                                      : (isDark
                                          ? AppColors.darkSurfaceElevated
                                          : AppColors.lightSurfaceElevated),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: msg.role == 'user'
                                        ? AppColors.primary
                                            .withValues(alpha: 0.25)
                                        : (isDark
                                            ? AppColors.darkSurfaceBorder
                                            : AppColors.lightSurfaceBorder),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          msg.role == 'user'
                                              ? 'Learner'
                                              : 'Socratic Tutor',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: msg.role == 'user'
                                                ? AppColors.primaryLight
                                                : AppColors.accent,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          'Turn #${msg.seq}',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: isDark
                                                ? AppColors.darkTextMuted
                                                : AppColors.lightTextMuted,
                                            fontSize: 10,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      msg.content,
                                      style:
                                          theme.textTheme.bodyMedium?.copyWith(
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // 7. Collapsible Revision Audit History
            if (detail.revisions.isNotEmpty) ...[
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: isDark
                        ? AppColors.darkSurfaceBorder
                        : AppColors.lightSurfaceBorder,
                  ),
                ),
                color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                child: Theme(
                  data: theme.copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    leading: const Icon(
                      Icons.history_outlined,
                      color: AppColors.secondary,
                    ),
                    title: Text(
                      'Revision Audit History',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      '${detail.revisions.length} previous versions recorded',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lightTextMuted,
                      ),
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Column(
                          children: [
                            for (final rev in detail.revisions)
                              Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppColors.darkSurfaceElevated
                                      : AppColors.lightSurfaceElevated,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Revision #${rev.revNo}',
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      '${rev.changedAt.month}/${rev.changedAt.day}/${rev.changedAt.year}',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                        color: isDark
                                            ? AppColors.darkTextMuted
                                            : AppColors.lightTextMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildStatColumn(
      String label, String value, ThemeData theme, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  /// Opens the edit modal allowing learners to modify their personal definition.
  void _openEditDialog(
    BuildContext context,
    WordDetailNotifier notifier,
    VocabEntry entry,
  ) {
    final defController =
        TextEditingController(text: entry.personalDefinition);
    final exampleController =
        TextEditingController(text: entry.exampleSentence ?? '');
    final notesController =
        TextEditingController(text: entry.contextualNotes ?? '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (bottomSheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(bottomSheetContext).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Edit Personal Understanding',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: defController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Personal Definition *',
                  hintText: 'Enter your own understanding of the word...',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: exampleController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Example Sentence (Optional)',
                  hintText: 'Use the word in your own context...',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: notesController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Contextual Notes (Optional)',
                  hintText: 'Any memory triggers, mnemonics, or scenarios...',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(bottomSheetContext).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      final updatedDef = defController.text.trim();
                      if (updatedDef.isEmpty) return;

                      Navigator.of(bottomSheetContext).pop();
                      final success = await notifier.updatePersonalFields(
                        personalDefinition: updatedDef,
                        exampleSentence: exampleController.text.trim().isNotEmpty
                            ? exampleController.text.trim()
                            : null,
                        contextualNotes: notesController.text.trim().isNotEmpty
                            ? notesController.text.trim()
                            : null,
                      );

                      if (success && mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Personal understanding updated'),
                          ),
                        );
                      }
                    },
                    child: const Text('Save Changes'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// Prompts user with confirmation dialog before deleting entry.
  void _confirmDelete(BuildContext context, WordDetailNotifier notifier) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete from Library?'),
          content: const Text(
            'Are you sure you want to remove this vocabulary entry from your personal library? This action will permanently remove all associated audit records.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                notifier.deleteWord();
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }
}
