import 'package:flutter/material.dart';

import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';

/// A small caption above a group, in the grouped-list voice of Settings.
class QuranSectionHeader extends StatelessWidget {
  const QuranSectionHeader(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsetsDirectional.only(
        start: AppSpacing.xs,
        bottom: AppSpacing.sm,
      ),
      child: Text(
        text,
        style: AppTextStyles.caption(
          context,
          fontSize: 12.5,
          color: tokens.inkMuted,
        ).copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// A titled group inside a sheet or a page: caption, content, optional note.
class QuranSection extends StatelessWidget {
  const QuranSection({
    super.key,
    required this.title,
    required this.child,
    this.footer,
  });

  final String title;
  final String? footer;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          QuranSectionHeader(title),
          child,
          if (footer != null)
            Padding(
              padding: const EdgeInsets.only(
                top: AppSpacing.sm,
                left: AppSpacing.xs,
                right: AppSpacing.xs,
              ),
              child: Text(
                footer!,
                style: AppTextStyles.caption(context, color: tokens.inkFaint),
              ),
            ),
        ],
      ),
    );
  }
}

/// A labelled slider with its value on the trailing side — one row of a card.
class QuranSliderRow extends StatelessWidget {
  const QuranSliderRow({
    super.key,
    required this.label,
    required this.display,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.divisions,
  });

  final String label;
  final String display;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: AppTextStyles.body(
                    context,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: tokens.ink,
                  ),
                ),
              ),
              Text(
                display,
                style: AppTextStyles.body(
                  context,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: tokens.brand,
                ),
              ),
            ],
          ),
        ),
        AppSlider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

/// The padding every slider card in a panel shares.
class QuranSliderCard extends StatelessWidget {
  const QuranSliderCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Column(children: children),
    );
  }
}
