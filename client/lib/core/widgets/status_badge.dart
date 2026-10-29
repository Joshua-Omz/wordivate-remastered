import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

enum StatusBadgeType { learning, committed, needsReview }

/// Compact status pill adhering to the UI Visual System.
/// Uses cyan outline & dot for 'Learning', mint for 'Committed', amber for 'Needs Review'.
class StatusBadge extends StatelessWidget {
  final StatusBadgeType type;
  final String? customLabel;

  const StatusBadge({
    super.key,
    required this.type,
    this.customLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Color badgeColor;
    String defaultText;

    switch (type) {
      case StatusBadgeType.learning:
        badgeColor = AppColors.accent; // Cyan #22D3EE
        defaultText = 'Learning';
        break;
      case StatusBadgeType.committed:
        badgeColor = AppColors.success; // Mint #4EC9B0
        defaultText = 'Committed';
        break;
      case StatusBadgeType.needsReview:
        badgeColor = AppColors.warning; // Amber #F59E0B
        defaultText = 'Needs Review';
        break;
    }

    final displayText = customLabel ?? defaultText;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: badgeColor.withValues(alpha: 0.4),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: badgeColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            displayText,
            style: theme.textTheme.labelSmall?.copyWith(
              color: badgeColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
