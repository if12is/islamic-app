import 'package:flutter/material.dart';

import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_icon_tile.dart';

/// Nothing to show: a mark, a line, and — when there is one — what to try.
///
/// Used wherever a list can be empty (no chapters, no search match, an empty
/// shelf) so each of them says so the same way.
class AzkarEmptyState extends StatelessWidget {
  const AzkarEmptyState({
    super.key,
    required this.message,
    this.hint,
    this.icon = Icons.search_off_rounded,
  });

  final String message;
  final String? hint;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIconTile(
              icon,
              role: AppIconRole.feature,
              tone: AppIconTone.neutral,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyles.display(
                context,
                fontSize: 16,
                color: tokens.ink,
              ),
            ),
            if (hint != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                hint!,
                textAlign: TextAlign.center,
                style: AppTextStyles.caption(context, color: tokens.inkMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
