// Purpose: Presentation screen for browsing, filtering, and searching the personal vocabulary library.
// Architecture: client/lib/features/library/presentation/library_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../application/library_notifier.dart';
import '../domain/library_filter.dart';
import '../domain/library_state.dart';
import '../domain/vocab_entry.dart';
import 'widgets/vocab_card.dart';

/// Screen presenting the learner's personal dictionary with offline SQLite caching,
/// debounced full-text search, and multi-dimensional filter chips.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final libraryState = ref.watch(libraryNotifierProvider);
    final notifier = ref.read(libraryNotifierProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Vocabulary Library'),
        actions: [
          // Sort Menu
          PopupMenuButton<LibrarySortOrder>(
            icon: const Icon(Icons.sort_outlined),
            tooltip: 'Sort entries',
            onSelected: (order) {
              notifier.setSortOrder(order);
            },
            itemBuilder: (context) => [
              for (final order in LibrarySortOrder.values)
                PopupMenuItem(
                  value: order,
                  child: Row(
                    children: [
                      if (notifier.filter.sortOrder == order)
                        const Icon(Icons.check, size: 18, color: AppColors.primary)
                      else
                        const SizedBox(width: 18),
                      const SizedBox(width: 8),
                      Text(order.label),
                    ],
                  ),
                ),
            ],
          ),
          // Refresh Icon
          IconButton(
            icon: const Icon(Icons.refresh_outlined),
            tooltip: 'Sync library',
            onPressed: () => notifier.refresh(),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Search & Filter Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Column(
                children: [
                  // Search Input
                  TextField(
                    controller: _searchController,
                    onChanged: (val) => notifier.setSearchQuery(val),
                    decoration: InputDecoration(
                      hintText: 'Search words, definitions, notes...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                notifier.setSearchQuery('');
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: isDark
                          ? AppColors.darkSurface
                          : AppColors.lightSurface,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: isDark
                              ? AppColors.darkSurfaceBorder
                              : AppColors.lightSurfaceBorder,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: isDark
                              ? AppColors.darkSurfaceBorder
                              : AppColors.lightSurfaceBorder,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Horizontal Filter Chips Row
                  _buildFilterChips(context, notifier.filter, notifier),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Subtle Background Sync Indicator
            if (libraryState is LibraryLoaded && libraryState.isSyncing)
              const LinearProgressIndicator(
                minHeight: 2,
                backgroundColor: Colors.transparent,
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
              ),

            // Content Body
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => notifier.refresh(),
                color: AppColors.primary,
                child: _buildBody(context, libraryState, notifier),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Builds horizontal scrollable filter chip bar.
  Widget _buildFilterChips(
    BuildContext context,
    LibraryFilter filter,
    LibraryNotifier notifier,
  ) {
    final isAllSelected =
        filter.partOfSpeech == null && filter.understandingFlag == null;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          // All Filter Chip
          FilterChip(
            selected: isAllSelected,
            label: const Text('All'),
            onSelected: (_) => notifier.clearFilters(),
            selectedColor: AppColors.primary.withValues(alpha: 0.2),
            checkmarkColor: AppColors.primary,
          ),
          const SizedBox(width: 8),

          // Needs Review Filter Chip
          FilterChip(
            selected:
                filter.understandingFlag == UnderstandingFlag.needsReview,
            label: const Text('Needs Review'),
            avatar: Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: AppColors.warning,
                shape: BoxShape.circle,
              ),
            ),
            onSelected: (selected) {
              notifier.setUnderstandingFlag(
                selected ? UnderstandingFlag.needsReview : null,
              );
            },
            selectedColor: AppColors.warning.withValues(alpha: 0.2),
            checkmarkColor: AppColors.warning,
          ),
          const SizedBox(width: 8),

          // Understood Filter Chip
          FilterChip(
            selected: filter.understandingFlag == UnderstandingFlag.ok,
            label: const Text('Understood'),
            avatar: Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: AppColors.success,
                shape: BoxShape.circle,
              ),
            ),
            onSelected: (selected) {
              notifier.setUnderstandingFlag(
                selected ? UnderstandingFlag.ok : null,
              );
            },
            selectedColor: AppColors.success.withValues(alpha: 0.2),
            checkmarkColor: AppColors.success,
          ),
          const SizedBox(width: 8),

          // Part of speech chips
          for (final pos in ['noun', 'verb', 'adjective']) ...[
            FilterChip(
              selected: filter.partOfSpeech == pos,
              label: Text(pos[0].toUpperCase() + pos.substring(1)),
              onSelected: (selected) {
                notifier.setPartOfSpeech(selected ? pos : null);
              },
              selectedColor: AppColors.primary.withValues(alpha: 0.2),
              checkmarkColor: AppColors.primary,
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  /// Builds the reactive main view based on current LibraryState.
  Widget _buildBody(
    BuildContext context,
    LibraryState state,
    LibraryNotifier notifier,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (state is LibraryLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (state is LibraryError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline,
                size: 48,
                color: AppColors.error,
              ),
              const SizedBox(height: 16),
              Text(
                'Failed to load library',
                style: theme.textTheme.titleMedium,
              ),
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
                onPressed: () => notifier.refresh(),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (state is LibraryLoaded) {
      if (state.entries.isEmpty) {
        // Empty Search Results vs Empty Overall Library
        if (state.filter.hasActiveFilters) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.search_off_outlined,
                    size: 52,
                    color: isDark
                        ? AppColors.darkTextMuted
                        : AppColors.lightTextMuted,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No matching words',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Try adjusting your search query or removing filters.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  OutlinedButton(
                    onPressed: () {
                      _searchController.clear();
                      notifier.clearFilters();
                    },
                    child: const Text('Clear Filters'),
                  ),
                ],
              ),
            ),
          );
        }

        // Empty Library State
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.collections_bookmark_outlined,
                  size: 56,
                  color: isDark
                      ? AppColors.darkTextMuted
                      : AppColors.lightTextMuted,
                ),
                const SizedBox(height: 16),
                Text(
                  'Your library is empty',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Words committed from your Socratic dialogue sessions will be archived here for lifelong recall.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: isDark
                        ? AppColors.darkTextMuted
                        : AppColors.lightTextMuted,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () => context.push(RouteNames.capture),
                  icon: const Icon(Icons.add),
                  label: const Text('Capture a Word'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }

      // Populated Entries List
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: state.entries.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final entry = state.entries[index];
          return VocabCard(
            entry: entry,
            onTap: () => context.push(RouteNames.wordDetailPath(entry.id)),
          );
        },
      );
    }

    return const SizedBox.shrink();
  }
}
