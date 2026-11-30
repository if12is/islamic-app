import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/star_outline.dart';
import '../../../../core/widgets/staggered_entrance.dart';
import 'home_progress.dart';

/// The gold card that sits under the prayer hero: pick up where you stopped.
///
/// The one place on the dashboard where a large block of the accent colour is
/// allowed. Text on it is the deep ink, never white. A thin bar shows how far
/// into the surah the reader got, and the whole card is the "continue" button.
class LastReadCard extends StatefulWidget {
  const LastReadCard({
    super.key,
    required this.label,
    required this.title,
    required this.position,
    required this.progress,
    required this.progressLabel,
    required this.actionLabel,
    required this.onTap,
    this.secondaryLabel,
    this.onSecondaryTap,
  });

  /// The small line above the title ("آخر قراءة").
  final String label;

  /// The surah.
  final String title;

  /// "الآية ٥ من ١١٠ · صفحة ٢٣".
  final String position;

  /// How far into the surah, 0..1.
  final double progress;
  final String progressLabel;
  final String actionLabel;
  final VoidCallback onTap;

  /// A second, quieter way on ("History"); its own button.
  final String? secondaryLabel;
  final VoidCallback? onSecondaryTap;

  @override
  State<LastReadCard> createState() => _LastReadCardState();
}

class _LastReadCardState extends State<LastReadCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final ink = tokens.onGold;
    final rtl = context.isAppRtl;

    return PressScale(
      pressed: _pressed,
      scale: 0.985,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadii.lgAll,
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: tokens.heroGradient,
          ),
          // A lit rim, like the edge of a glass plate catching the light.
          border: Border.all(
            color: tokens.surfaceRaised.withValues(alpha: 0.45),
          ),
          boxShadow: AppShadows.lift(tokens.ink),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: AppRadii.lgAll,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            onHighlightChanged: (value) => setState(() => _pressed = value),
            child: Stack(
              children: [
                // An eight-point star, too large for the card, bleeding off
                // the end edge: texture, not a picture.
                PositionedDirectional(
                  end: -34,
                  top: -30,
                  width: 190,
                  height: 190,
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: StarOutlinePainter(
                        color: ink.withValues(alpha: 0.08),
                        strokeWidth: 1.2,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: ink.withValues(alpha: 0.12),
                                borderRadius: AppRadii.pillAll,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.auto_stories_rounded,
                                    size: 15,
                                    color: ink,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      widget.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.caption(
                                        context,
                                        color: ink,
                                        fontSize: 12.5,
                                      ).copyWith(fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          const Spacer(),
                          if (widget.secondaryLabel != null &&
                              widget.onSecondaryTap != null)
                            _HistoryButton(
                              label: widget.secondaryLabel!,
                              onTap: widget.onSecondaryTap!,
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        widget.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.display(
                          context,
                          fontSize: 28,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.position,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption(
                          context,
                          color: ink.withValues(alpha: 0.84),
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      LayoutBuilder(
                        builder: (context, box) {
                          final wide = box.maxWidth >= 290;
                          final progress = Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AnimatedBar(
                                value: widget.progress,
                                height: 7,
                                color: ink,
                                track: ink.withValues(alpha: 0.16),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                widget.progressLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.caption(
                                  context,
                                  color: ink.withValues(alpha: 0.78),
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          );
                          final button = Container(
                            height: 44,
                            width: wide ? null : double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg,
                            ),
                            decoration: BoxDecoration(
                              color: ink,
                              borderRadius: AppRadii.pillAll,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: Text(
                                    widget.actionLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: AppTextStyles.bodyFamily,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: tokens.goldBright,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  rtl
                                      ? Icons.arrow_back_rounded
                                      : Icons.arrow_forward_rounded,
                                  size: 18,
                                  color: tokens.goldBright,
                                ),
                              ],
                            ),
                          );
                          if (wide) {
                            return Row(
                              children: [
                                Expanded(child: progress),
                                const SizedBox(width: AppSpacing.lg),
                                button,
                              ],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              progress,
                              const SizedBox(height: AppSpacing.md),
                              button,
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryButton extends StatelessWidget {
  const _HistoryButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = context.tokens.onGold;

    return Material(
      color: Colors.transparent,
      borderRadius: AppRadii.pillAll,
      child: InkWell(
        borderRadius: AppRadii.pillAll,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.history_rounded, size: 17, color: ink),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: AppTextStyles.bodyFamily,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
