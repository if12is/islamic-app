import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';

/// One of the three self-grading choices after a review: a flat tinted tile
/// with the verdict and, under it, when the passage will come back.
///
/// Flat on purpose: three glass buttons would spend the screen's glass budget
/// on something that sits next to a glass selector. It gives the springy
/// press the rest of the app has.
class HifzGradeTile extends StatefulWidget {
  const HifzGradeTile({
    super.key,
    required this.label,
    required this.caption,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  final String label;

  /// "Tomorrow", "in 4 d"…
  final String caption;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  @override
  State<HifzGradeTile> createState() => _HifzGradeTileState();
}

class _HifzGradeTileState extends State<HifzGradeTile> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final reduce = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      button: true,
      label: '${widget.label}, ${widget.caption}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: () {
          HapticFeedback.lightImpact();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _down ? 0.95 : 1,
          duration: reduce ? Duration.zero : AppMotion.fast,
          curve: Curves.easeOutBack,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 84),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: widget.color.withValues(alpha: _down ? 0.24 : 0.14),
                borderRadius: BorderRadius.circular(AppRadii.md),
                border: Border.all(
                  color: widget.color.withValues(alpha: 0.38),
                  width: 0.9,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.md,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(widget.icon, size: 22, color: widget.color),
                    const SizedBox(height: 4),
                    Text(
                      widget.label,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.display(
                        context,
                        fontSize: 15,
                        color: tokens.ink,
                      ),
                    ),
                    Text(
                      widget.caption,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.caption(context, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
