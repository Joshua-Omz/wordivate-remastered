// Purpose: Commit Dialog allowing the learner to review AI comprehension assessment, inspect candidate definition, and atomically persist into library.
// Architecture: client/lib/features/socratic_session/presentation/widgets/commit_dialog.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/word_button.dart';
import '../../../../core/widgets/word_text_field.dart';
import '../../application/socratic_notifier.dart';
import '../../domain/socratic_models.dart';

/// Modal dialog providing side-by-side definition comparison, AI comprehension assessment, and atomic commit confirmation.
class CommitDialog extends ConsumerStatefulWidget {
  final String sessionId;
  final String wordText;
  final CommitDraft draft;

  const CommitDialog({
    super.key,
    required this.sessionId,
    required this.wordText,
    required this.draft,
  });

  @override
  ConsumerState<CommitDialog> createState() => _CommitDialogState();
}

class _CommitDialogState extends ConsumerState<CommitDialog> {
  late final TextEditingController _definitionController;
  late final TextEditingController _exampleController;
  bool _isCommitting = false;

  @override
  void initState() {
    super.initState();
    // Pre-fill with candidate definition synthesized strictly from user statements (SRS FR-023)
    _definitionController = TextEditingController(
      text: widget.draft.candidatePersonalDefinition,
    );
    _exampleController = TextEditingController(
      text: widget.draft.candidateExampleSentence ?? '',
    );
  }

  @override
  void dispose() {
    _definitionController.dispose();
    _exampleController.dispose();
    super.dispose();
  }

  Future<void> _handleConfirmCommit() async {
    final personalDef = _definitionController.text.trim();
    if (personalDef.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please provide your personal definition before committing.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isCommitting = true);

    final result = await ref
        .read(socraticSessionNotifierProvider(widget.sessionId).notifier)
        .commitSession(
          personalDefinition: personalDef,
          exampleSentence: _exampleController.text.trim(),
        );

    if (mounted) {
      setState(() => _isCommitting = false);
      if (result != null) {
        Navigator.of(context).pop(result);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to commit entry. Please try again.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isSufficient = widget.draft.isSufficient;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header & Word Badge
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.bookmark_added_outlined,
                      color: AppColors.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Commit to Library', style: theme.textTheme.titleMedium),
                        Text(
                          widget.wordText,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: _isCommitting ? null : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // AI Assessment Banner
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isSufficient
                      ? AppColors.success.withValues(alpha: 0.12)
                      : AppColors.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSufficient
                        ? AppColors.success.withValues(alpha: 0.3)
                        : AppColors.warning.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          isSufficient ? Icons.check_circle : Icons.info_outline,
                          size: 18,
                          color: isSufficient ? AppColors.success : AppColors.warning,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isSufficient ? 'Comprehension Verified' : 'Needs Review',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: isSufficient ? AppColors.success : AppColors.warning,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.draft.reasoning,
                      style: theme.textTheme.bodySmall?.copyWith(height: 1.35),
                    ),
                    if (widget.draft.discrepancyNote != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Note: ${widget.draft.discrepancyNote!}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontStyle: FontStyle.italic,
                          color: AppColors.warning,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Personal Definition Input
              WordTextField(
                controller: _definitionController,
                labelText: 'Your Personal Definition',
                hintText: 'Express your understanding in your own words...',
                maxLines: 3,
                enabled: !_isCommitting,
              ),
              const SizedBox(height: 14),

              // Example Sentence Input
              WordTextField(
                controller: _exampleController,
                labelText: 'Practical Example Sentence (Optional)',
                hintText: 'Write a sentence applying this word in everyday context...',
                maxLines: 2,
                enabled: !_isCommitting,
              ),
              const SizedBox(height: 22),

              // Actions
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  WordButton(
                    label: 'Cancel',
                    variant: WordButtonVariant.text,
                    onPressed: _isCommitting ? null : () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 12),
                  WordButton(
                    label: 'Confirm Commit',
                    isLoading: _isCommitting,
                    onPressed: _isCommitting ? null : _handleConfirmCommit,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
