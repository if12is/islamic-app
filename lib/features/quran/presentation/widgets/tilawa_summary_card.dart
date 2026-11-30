import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../domain/entities/recitation_summary.dart';
import '../../domain/entities/tilawa_event.dart';
import 'hifz_progress_ring.dart';

/// What the session found, said gently. It is a mirror, not a judge: the
/// listener can miss words, so the copy reports what was heard and what was
/// flagged, and leaves the verdict to the reciter.
class TilawaSummaryCard extends StatelessWidget {
  const TilawaSummaryCard({
    super.key,
    required this.summary,
    required this.mistakes,
    required this.onAgain,
    required this.concealed,
    required this.onToggleText,
  });

  final RecitationSummary summary;

  /// The slips the engine confirmed, in order (for the list).
  final List<TilawaMistake> mistakes;
  final VoidCallback onAgain;

  /// Whether the words are still hidden, to label the text toggle.
  final bool concealed;
  final VoidCallback onToggleText;

  static String errorKey(MistakeKind kind) => switch (kind) {
    MistakeKind.wrongWord => 'recite_err_wrong_word',
    MistakeKind.omittedWord => 'recite_err_omitted_word',
    MistakeKind.addedWord => 'recite_err_added_word',
    MistakeKind.skippedPassage => 'recite_err_skipped_passage',
  };

  String _copy(BuildContext context) {
    final key = switch (summary.outcome) {
      RecitationOutcome.silent => 'recite_x_sum_silent',
      RecitationOutcome.slips => 'recite_x_sum_slips',
      RecitationOutcome.gaps => 'recite_x_sum_gaps',
      RecitationOutcome.partial => 'recite_x_sum_partial',
      RecitationOutcome.complete => 'recite_x_sum_complete',
    };
    return context
        .tr(key)
        .replaceAll('{n}', localizeDigits(context, '${summary.heard}'))
        .replaceAll('{total}', localizeDigits(context, '${summary.total}'));
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final outcome = summary.outcome;
    final ringColour = switch (outcome) {
      RecitationOutcome.slips => tokens.danger,
      RecitationOutcome.gaps => tokens.goldInk,
      RecitationOutcome.silent => tokens.inkFaint,
      _ => tokens.brand,
    };

    return AppCard(
      corners: outcome == RecitationOutcome.complete,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HifzProgressRing(
                size: 78,
                strokeWidth: 7,
                value: summary.coverage,
                color: ringColour,
                duration: const Duration(milliseconds: 900),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      localizeDigits(context, '${summary.heard}'),
                      style: AppTextStyles.display(
                        context,
                        fontSize: 20,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      localizeDigits(context, '/${summary.total}'),
                      style: AppTextStyles.caption(context, fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('recite_x_sum_title'),
                      style: AppTextStyles.display(context, fontSize: 17),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _copy(context),
                      style: AppTextStyles.body(
                        context,
                        fontSize: 13.5,
                        color: tokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              _Stat(
                icon: Icons.check_circle_rounded,
                colour: tokens.brand,
                count: summary.recited + summary.tentative,
                label: context.tr('recite_x_sum_recited'),
              ),
              if (summary.unverified > 0)
                _Stat(
                  icon: Icons.hearing_disabled_rounded,
                  colour: tokens.goldInk,
                  count: summary.unverified,
                  label: context.tr('recite_legend_unverified'),
                ),
              for (final entry in summary.mistakes.entries)
                _Stat(
                  icon: Icons.error_rounded,
                  colour: tokens.danger,
                  count: entry.value,
                  label: context.tr(errorKey(entry.key)),
                ),
            ],
          ),
          if (mistakes.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              context.tr('recite_mistakes'),
              style: AppTextStyles.caption(context, color: tokens.ink),
            ),
            const SizedBox(height: 6),
            for (final m in mistakes)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    Icon(Icons.circle, size: 6, color: tokens.danger),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${context.tr(errorKey(m.kind))} · '
                        '${localizeDigits(context, '${m.location.ayah}:${m.location.word}')}',
                        style: AppTextStyles.caption(context),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: AppSpacing.md),
          Text(
            context.tr('recite_x_sum_mirror'),
            style: AppTextStyles.caption(context, fontSize: 11.5),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: AppGlassButton(
                  label: context.tr('recite_x_again'),
                  icon: Icons.replay_rounded,
                  style: AppButtonStyle.primary,
                  onPressed: onAgain,
                  expand: true,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              AppGlassButton(
                label:
                    concealed
                        ? context.tr('recite_x_show_text')
                        : context.tr('recite_x_hide_text'),
                icon:
                    concealed
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                style: AppButtonStyle.glass,
                onPressed: onToggleText,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.colour,
    required this.count,
    required this.label,
  });

  final IconData icon;
  final Color colour;
  final int count;
  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colour.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 14, 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: colour),
            const SizedBox(width: 6),
            Text(
              localizeDigits(context, '$count'),
              style: AppTextStyles.display(context, fontSize: 14),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: AppTextStyles.caption(
                  context,
                  fontSize: 12.5,
                  color: tokens.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
