// Purpose: Modal dialog for low-friction word capture, real-time lexical preview, and Socratic session creation.
// Architecture: client/lib/features/capture/presentation/capture_modal.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/word_button.dart';
import '../../../core/widgets/word_text_field.dart';
import '../application/capture_notifier.dart';
import '../domain/capture_state.dart';

/// Modal bottom sheet allowing learners to record an unfamiliar word in <= 2 interactions (SRS Section 2.1).
class CaptureModal extends ConsumerStatefulWidget {
  const CaptureModal({super.key});

  @override
  ConsumerState<CaptureModal> createState() => _CaptureModalState();
}

class _CaptureModalState extends ConsumerState<CaptureModal> {
  final _wordController = TextEditingController();
  final _contextController = TextEditingController();
  Timer? _debounceTimer;

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _wordController.dispose();
    _contextController.dispose();
    super.dispose();
  }

  void _onWordChanged(String value) {
    _debounceTimer?.cancel();
    final trimmed = value.trim();

    if (trimmed.length < 2) {
      ref.read(captureNotifierProvider.notifier).reset();
      return;
    }

    // Debounce lexical dictionary lookup by 400ms to avoid flooding the API while typing
    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
      ref.read(captureNotifierProvider.notifier).lookup(trimmed);
    });
  }

  Future<void> _handleStartSession() async {
    final word = _wordController.text.trim();
    if (word.isEmpty) return;

    final sessionResult =
        await ref.read(captureNotifierProvider.notifier).startSession(
              wordText: word,
              contextNote: _contextController.text.trim(),
            );

    if (sessionResult != null && mounted) {
      // Close capture modal and transition into Socratic chat
      context.pop();
      context.push(RouteNames.sessionPath(sessionResult.sessionId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final captureState = ref.watch(captureNotifierProvider);
    final isStarting = captureState is CaptureStarting;

    // Listen for fatal network failures and surface via SnackBar
    ref.listen<CaptureState>(captureNotifierProvider, (previous, next) {
      if (next is CaptureFailure && !next.isNotFound) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.message),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Capture Word'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: isStarting ? null : () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Record an Unfamiliar Word',
                style: theme.textTheme.displayMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Enter the word you came across and an optional sentence where you encountered it.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 24),

              // Headword Input Field
              WordTextField(
                controller: _wordController,
                labelText: 'Word / Headword',
                hintText: 'e.g. serendipity, egregious, mitigate',
                autofocus: true,
                enabled: !isStarting,
                onChanged: _onWordChanged,
                onSubmitted: (_) => _handleStartSession(),
              ),
              const SizedBox(height: 12),

              // Lexical Sense Preview Container
              _buildLexicalPreview(captureState, isDark, theme),
              const SizedBox(height: 16),

              // Context Input Field
              WordTextField(
                controller: _contextController,
                labelText: 'Encountered Context (Optional)',
                hintText:
                    'e.g. "The emergency team took immediate steps to mitigate the disaster."',
                maxLines: 3,
                enabled: !isStarting,
              ),
              const SizedBox(height: 28),

              // Socratic Clarification Action Button (<= 2 interactions)
              WordButton(
                label: 'Begin Socratic Clarification',
                icon: const Icon(Icons.forum_outlined,
                    color: Colors.white, size: 20),
                isLoading: isStarting,
                onPressed: _wordController.text.trim().isEmpty || isStarting
                    ? null
                    : _handleStartSession,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds the real-time lexical preview card based on CaptureState.
  Widget _buildLexicalPreview(
      CaptureState state, bool isDark, ThemeData theme) {
    if (state is CaptureSearching) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2.0,
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.accent),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Looking up authoritative dictionary snapshot...',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.accent,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
      );
    }

    if (state is CaptureLoaded) {
      final result = state.result;
      final selectedSense = state.selectedSense;

      return Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark
                ? AppColors.darkSurfaceBorder
                : AppColors.lightSurfaceBorder,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.menu_book_outlined,
                    size: 16, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(
                  result.wordText,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (result.phonetic != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    result.phonetic!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.accent,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
                const Spacer(),
                if (selectedSense != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      selectedSense.partOfSpeech.toUpperCase(),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
            if (selectedSense != null) ...[
              const SizedBox(height: 8),
              Text(
                selectedSense.definition,
                style: theme.textTheme.bodyMedium?.copyWith(
                  height: 1.4,
                ),
              ),
              if (selectedSense.example != null) ...[
                const SizedBox(height: 6),
                Text(
                  '“${selectedSense.example!}”',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ],
            // Sense switcher pills when multiple senses exist
            if (result.senses.length > 1) ...[
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: result.senses.map((sense) {
                    final isSelected = sense == selectedSense;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(
                          sense.partOfSpeech.isNotEmpty
                              ? sense.partOfSpeech
                              : 'Sense',
                          style: TextStyle(
                            fontSize: 11,
                            color: isSelected
                                ? Colors.white
                                : (isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.lightTextPrimary),
                          ),
                        ),
                        selected: isSelected,
                        selectedColor: AppColors.primary,
                        backgroundColor: isDark
                            ? AppColors.darkBackground
                            : AppColors.lightBackground,
                        onSelected: (_) {
                          ref
                              .read(captureNotifierProvider.notifier)
                              .selectSense(sense);
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (state is CaptureFailure && state.isNotFound) {
      return Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.accent.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.accent.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.info_outline, size: 18, color: AppColors.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'No dictionary snapshot found. You can still proceed to explore with the Socratic AI.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.accent,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }
}
