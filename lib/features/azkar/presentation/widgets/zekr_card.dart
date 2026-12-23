import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/arabic_text_block.dart';
import '../../data/models/azkar_models.dart';
import '../../domain/azkar_source.dart';
import 'azkar_motion.dart';
import 'ring_counter.dart';
import 'zekr_source_line.dart';

/// One dhikr: its text (revelation framed and in the Mushaf face), what it
/// brings, where it is narrated, and a counter that answers every tap.
///
/// The whole card is the tap target; the ring is where the answer shows. A
/// finished one steps back, so what is left to say is what stands out.
class ZekrCard extends StatelessWidget {
  const ZekrCard({
    super.key,
    required this.index,
    required this.zekr,
    required this.count,
    required this.onTap,
    required this.onReset,
    this.source,
  });

  final int index;
  final ZekrItem zekr;
  final int count;
  final VoidCallback onTap;
  final VoidCallback onReset;

  /// Attribution, grade and explanation, when the dhikr has a reviewed one.
  final AzkarSource? source;

  bool get isDone => count >= zekr.targetCount;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final remaining = (zekr.targetCount - count).clamp(0, zekr.targetCount);

    return SpringPress(
      enabled: !isDone,
      pressedScale: 0.985,
      child: AnimatedOpacity(
        duration: AppMotion.base,
        opacity: isDone ? 0.74 : 1,
        child: AppCard(
          onTap: isDone ? null : onTap,
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(context, tokens),
              const SizedBox(height: AppSpacing.md),
              ArabicTextBlock(text: zekr.textAr),
              if (zekr.virtue.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                _virtue(context, tokens),
              ],
              if (zekr.reference.isNotEmpty &&
                  !(source?.covers(zekr.reference) ?? false)) ...[
                const SizedBox(height: AppSpacing.md),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Icon(
                        Icons.menu_book_outlined,
                        size: 15,
                        color: tokens.inkFaint,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm - 2),
                    Expanded(
                      child: Text(
                        '${context.tr('narrated_by')}: ${zekr.reference}',
                        style: AppTextStyles.caption(context),
                      ),
                    ),
                  ],
                ),
              ],
              if (source case final source?) ...[
                const SizedBox(height: AppSpacing.xs),
                ZekrSourceLine(source: source, zekr: zekr.textAr),
              ],
              const SizedBox(height: AppSpacing.md),
              _footer(context, tokens, remaining),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, AppTokens tokens) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: tokens.ink.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(34 / 3),
          ),
          child: Text(
            localizeDigits(context, '$index'),
            style: AppTextStyles.display(
              context,
              fontSize: 14,
              color: tokens.inkMuted,
            ),
          ),
        ),
        const Spacer(),
        if (zekr.targetCount > 1)
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 5,
            ),
            decoration: BoxDecoration(
              color: tokens.brand.withValues(alpha: 0.11),
              borderRadius: AppRadii.pillAll,
            ),
            child: Text(
              '${context.tr('repeat_label')} '
              '${localizeDigits(context, '${zekr.targetCount}')}',
              style: AppTextStyles.caption(
                context,
                color: tokens.brand,
                fontSize: 12,
              ),
            ),
          ),
      ],
    );
  }

  Widget _virtue(BuildContext context, AppTokens tokens) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: tokens.gold.withValues(alpha: tokens.isDark ? 0.10 : 0.12),
        borderRadius: AppRadii.mdAll,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(Icons.auto_awesome, size: 16, color: tokens.goldInk),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              zekr.virtue,
              style: AppTextStyles.caption(context, color: tokens.inkMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _footer(BuildContext context, AppTokens tokens, int remaining) {
    return Row(
      children: [
        if (count > 0) ...[
          AppIconButton(
            icon: Icons.refresh_rounded,
            tooltip: context.tr('reset'),
            flat: true,
            size: 44,
            iconSize: 19,
            onPressed: onReset,
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
        Expanded(
          child: AnimatedSwitcher(
            duration: AppMotion.fast,
            child: Text(
              isDone
                  ? context.tr('zekr_done')
                  : AppLocalizations.translate(
                    Localizations.localeOf(context).languageCode,
                    'azkar_tap_remaining',
                    replacements: {'n': localizeDigits(context, '$remaining')},
                  ),
              key: ValueKey(isDone ? -1 : remaining),
              style: AppTextStyles.caption(
                context,
                color: isDone ? tokens.brand : tokens.inkMuted,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        _counter(context, tokens),
      ],
    );
  }

  Widget _counter(BuildContext context, AppTokens tokens) {
    final target = zekr.targetCount;
    final progress = target == 0 ? 1.0 : count / target;

    return Semantics(
      container: true,
      label:
          '${localizeDigits(context, '$count')} / '
          '${localizeDigits(context, '$target')}',
      child: RingCounter(
        size: 68,
        strokeWidth: 6,
        value: count,
        progress: progress,
        complete: isDone,
        milestone:
            (previous, current) => previous < target && current >= target,
        center: _Well(
          child: AnimatedSwitcher(
            duration: AppMotion.fast,
            transitionBuilder:
                (child, animation) => ScaleTransition(
                  scale: animation,
                  child: FadeTransition(opacity: animation, child: child),
                ),
            child:
                isDone
                    ? Icon(
                      Icons.check_rounded,
                      key: const ValueKey('done'),
                      size: 30,
                      color: tokens.brand,
                    )
                    : Text(
                      localizeDigits(context, '$count'),
                      key: ValueKey(count),
                      style: AppTextStyles.display(
                        context,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: tokens.ink,
                      ),
                    ),
          ),
        ),
      ),
    );
  }
}

/// A faint disc under the number, so an empty counter still reads as a button.
class _Well extends StatelessWidget {
  const _Well({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: tokens.brand.withValues(alpha: tokens.isDark ? 0.14 : 0.09),
      ),
      child: child,
    );
  }
}
