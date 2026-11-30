import 'package:flutter/material.dart';

import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_controls.dart';

/// A page with nothing to show yet: a quiet glyph on a soft disc, one line of
/// what this place is for, and — when there is a way in — one button.
class QuranEmptyState extends StatelessWidget {
  const QuranEmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: tokens.brand.withValues(alpha: 0.10),
              ),
              child: Icon(icon, size: 40, color: tokens.brand),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.body(
                context,
                fontSize: 15,
                height: 1.6,
                color: tokens.inkMuted,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.lg),
              AppGlassButton(
                label: actionLabel!,
                style: AppButtonStyle.primary,
                onPressed: onAction,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A failed load: what went wrong in words, and a way to try again.
class QuranErrorState extends StatelessWidget {
  const QuranErrorState({
    super.key,
    required this.message,
    this.retryLabel,
    this.onRetry,
  });

  final String message;
  final String? retryLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 40, color: tokens.danger),
            const SizedBox(height: AppSpacing.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.body(
                context,
                fontSize: 15,
                height: 1.6,
                color: tokens.danger,
              ),
            ),
            if (retryLabel != null && onRetry != null) ...[
              const SizedBox(height: AppSpacing.lg),
              AppGlassButton(
                label: retryLabel!,
                icon: Icons.refresh_rounded,
                style: AppButtonStyle.primary,
                onPressed: onRetry,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The spinner a page shows while it loads.
class QuranLoading extends StatelessWidget {
  const QuranLoading({super.key});

  @override
  Widget build(BuildContext context) =>
      const Center(child: AppProgress.circular(size: 28));
}
