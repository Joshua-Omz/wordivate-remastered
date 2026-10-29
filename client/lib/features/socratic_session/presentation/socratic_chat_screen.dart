// Purpose: Interactive Socratic conversation screen featuring real-time SSE token streaming, chat bubbles, and commit flow.
// Architecture: client/lib/features/socratic_session/presentation/socratic_chat_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../application/socratic_notifier.dart';
import '../domain/socratic_models.dart';
import '../domain/socratic_state.dart';
import 'widgets/commit_dialog.dart';

/// Screen hosting the real-time Socratic dialogue between the learner and the AI tutor.
class SocraticChatScreen extends ConsumerStatefulWidget {
  final String sessionId;

  const SocraticChatScreen({
    super.key,
    required this.sessionId,
  });

  @override
  ConsumerState<SocraticChatScreen> createState() => _SocraticChatScreenState();
}

class _SocraticChatScreenState extends ConsumerState<SocraticChatScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  bool _isComposing = false;

  @override
  void initState() {
    super.initState();
    _messageController.addListener(() {
      final isNotEmpty = _messageController.text.trim().isNotEmpty;
      if (isNotEmpty != _isComposing) {
        setState(() => _isComposing = isNotEmpty);
      }
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _handleSendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    _messageController.clear();
    setState(() => _isComposing = false);

    _scrollToBottom();
    await ref
        .read(socraticSessionNotifierProvider(widget.sessionId).notifier)
        .sendMessage(text);
    _scrollToBottom();
  }

  Future<void> _handleOpenCommitDialog(
      String wordText, BuildContext context) async {
    final notifier =
        ref.read(socraticSessionNotifierProvider(widget.sessionId).notifier);

    // Fetch AI structured synthesis draft
    final draft = await notifier.getCommitDraft();
    if (!mounted) return;

    if (draft == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to generate commit draft. Please try again.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final commitResult = await showDialog<CommitResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CommitDialog(
        sessionId: widget.sessionId,
        wordText: wordText,
        draft: draft,
      ),
    );

    if (commitResult != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Successfully committed "${commitResult.wordText}" to your library!'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
      // Navigate to the library screen
      context.go(RouteNames.library);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final chatState =
        ref.watch(socraticSessionNotifierProvider(widget.sessionId));

    // Auto-scroll as streaming tokens arrive
    if (chatState is SocraticActive && chatState.isStreaming) {
      _scrollToBottom();
    }

    return Scaffold(
      appBar: AppBar(
        title: _buildAppBarTitle(chatState, theme),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        actions: [
          if (chatState is SocraticActive) ...[
            TextButton(
              onPressed: chatState.isStreaming
                  ? null
                  : () => _handleOpenCommitDialog(
                        chatState.session.wordText,
                        context,
                      ),
              child: const Text(
                'Commit',
                style: TextStyle(
                  color: AppColors.success,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (value) async {
                final notifier = ref.read(
                    socraticSessionNotifierProvider(widget.sessionId).notifier);
                if (value == 'abandon') {
                  await notifier.abandonSession();
                  if (context.mounted) context.pop();
                } else if (value == 'resume') {
                  await notifier.resumeSession();
                }
              },
              itemBuilder: (context) => [
                if (chatState.session.isActive)
                  const PopupMenuItem(
                    value: 'abandon',
                    child: Row(
                      children: [
                        Icon(Icons.cancel_outlined, size: 18, color: AppColors.error),
                        SizedBox(width: 8),
                        Text('Abandon Session'),
                      ],
                    ),
                  ),
                if (chatState.session.isAbandoned)
                  const PopupMenuItem(
                    value: 'resume',
                    child: Row(
                      children: [
                        Icon(Icons.restart_alt, size: 18, color: AppColors.primary),
                        SizedBox(width: 8),
                        Text('Resume Session'),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: _buildChatBody(chatState, isDark, theme)),
            if (chatState is SocraticActive)
              _buildInputBar(chatState, isDark, theme),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBarTitle(SocraticSessionState state, ThemeData theme) {
    if (state is SocraticActive) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Socratic Session'),
          Text(
            state.session.wordText,
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppColors.accent,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      );
    }
    return const Text('Socratic Session');
  }

  Widget _buildChatBody(
      SocraticSessionState state, bool isDark, ThemeData theme) {
    if (state is SocraticLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (state is SocraticError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: AppColors.error),
              const SizedBox(height: 12),
              Text(state.message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
                onPressed: () {
                  ref
                      .read(socraticSessionNotifierProvider(widget.sessionId)
                          .notifier)
                      .loadSession();
                },
              ),
            ],
          ),
        ),
      );
    }

    if (state is SocraticActive) {
      final messages = state.messages;
      final isStreaming = state.isStreaming;
      final streamingText = state.streamingText;

      final totalItems = messages.length + (isStreaming ? 1 : 0);

      return ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.all(16),
        itemCount: totalItems,
        itemBuilder: (context, index) {
          if (index < messages.length) {
            final msg = messages[index];
            return _buildMessageBubble(msg, isDark, theme);
          } else {
            // Live streaming assistant bubble
            return _buildStreamingBubble(streamingText ?? '', isDark, theme);
          }
        },
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildMessageBubble(
      SocraticMessage message, bool isDark, ThemeData theme) {
    if (message.isUser) {
      // User Message Bubble (Right aligned)
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 14, left: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
              bottomLeft: Radius.circular(16),
              bottomRight: Radius.circular(4),
            ),
          ),
          child: Text(
            message.content,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: Colors.white,
            ),
          ),
        ),
      );
    } else {
      // Assistant Message Bubble (Left aligned)
      return Container(
        margin: const EdgeInsets.only(bottom: 14, right: 32),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Tutor Avatar
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.secondary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Center(
                child: Text(
                  'W',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(4),
                    topRight: Radius.circular(16),
                    bottomLeft: Radius.circular(16),
                    bottomRight: Radius.circular(16),
                  ),
                  border: Border.all(
                    color: isDark
                        ? AppColors.darkSurfaceBorder
                        : AppColors.lightSurfaceBorder,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AI Tutor',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.primaryLight,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      message.content,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildStreamingBubble(
      String currentText, bool isDark, ThemeData theme) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14, right: 32),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primary, AppColors.secondary],
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Center(
              child: Text(
                'W',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                  bottomRight: Radius.circular(16),
                ),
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
                      Text(
                        'AI Tutor',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppColors.primaryLight,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const SizedBox(
                        width: 10,
                        height: 10,
                        child: CircularProgressIndicator(strokeWidth: 1.5),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    currentText.isEmpty ? 'Thinking...' : currentText,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      height: 1.4,
                      fontStyle: currentText.isEmpty
                          ? FontStyle.italic
                          : FontStyle.normal,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputBar(
      SocraticActive state, bool isDark, ThemeData theme) {
    final isStreaming = state.isStreaming;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        border: Border(
          top: BorderSide(
            color: isDark
                ? AppColors.darkSurfaceBorder
                : AppColors.lightSurfaceBorder,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              enabled: !isStreaming,
              textCapitalization: TextCapitalization.sentences,
              keyboardType: TextInputType.multiline,
              maxLines: 4,
              minLines: 1,
              decoration: InputDecoration(
                hintText: isStreaming
                    ? 'AI is responding...'
                    : 'Type your explanation...',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            style: IconButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.4),
            ),
            icon: const Icon(Icons.arrow_upward, size: 20),
            onPressed:
                !_isComposing || isStreaming ? null : _handleSendMessage,
          ),
        ],
      ),
    );
  }
}
