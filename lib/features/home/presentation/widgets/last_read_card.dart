import 'package:flutter/material.dart';

import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/photo_card_background.dart';
import '../../../../core/widgets/staggered_entrance.dart';
import 'home_progress.dart';

/// The card that sits under the prayer hero: pick up where you stopped.
///
/// It lies on a photograph of an illuminated Quran opening, under a deep green
/// scrim, so its text is light and its one accent - the "continue" button and
/// the progress bar - is the gold. A thin bar shows how far into the surah the
/// reader got, and the whole card is the "continue" button.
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
    final ink = PhotoCardBackground.ink;
    final gold = PhotoCardBackground.accent(tokens);

    return PressScale(
      pressed: _pressed,
      scale: 0.985,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadii.lgAll,
          boxShadow: AppShadows.lift(tokens.ink),
        ),
        child: PhotoCardBackground(
          photo: CardPhoto.quran,
          // The ripple needs a Material above the picture, not under it.
          child: Material(
            color: Colors.transparent,
            borderRadius: AppRadii.lgAll,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: (value) => setState(() => _pressed = value),
              child: Padding(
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
                              color: ink.withValues(alpha: 0.16),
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
                        color: PhotoCardBackground.inkMuted,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    LayoutBuilder(
                      builder: (context, box) {
                        // Side by side only when the button and a readable bar both fit: the
                        // button grows with the text scale, so the threshold does too.
                        final scale = MediaQuery.textScalerOf(context).scale(1);
                        final wide =
                            box.maxWidth >= 290 * scale.clamp(1.0, 2.0);
                        final progress = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AnimatedBar(
                              value: widget.progress,
                              height: 7,
                              color: gold,
                              track: ink.withValues(alpha: 0.24),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              widget.progressLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.caption(
                                context,
                                color: PhotoCardBackground.inkMuted,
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
                            color: gold,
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
                                    color: tokens.onGold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 18,
                                color: tokens.onGold,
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
    final ink = PhotoCardBackground.ink;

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
