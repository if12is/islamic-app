import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../shared/providers/display_font_provider.dart';

/// Three faces for titles, each drawn in itself so the choice is visible
/// before it is made.
class DisplayFontCard extends ConsumerWidget {
  const DisplayFontCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final current = ref.watch(displayFontProvider);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AppIconTile(
                Icons.text_fields_rounded,
                role: AppIconRole.row,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  context.tr('display_font_title'),
                  style: AppTextStyles.display(context, fontSize: 18),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            context.tr('display_font_desc'),
            style: AppTextStyles.caption(context, color: tokens.inkMuted),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              for (final font in DisplayFont.values) ...[
                if (font != DisplayFont.values.first)
                  const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _FontChoice(
                    font: font,
                    selected: font == current,
                    onTap:
                        () => ref.read(displayFontProvider.notifier).set(font),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _FontChoice extends StatelessWidget {
  const _FontChoice({
    required this.font,
    required this.selected,
    required this.onTap,
  });

  final DisplayFont font;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final ink = selected ? Theme.of(context).colorScheme.onPrimary : tokens.ink;

    return Semantics(
      button: true,
      selected: selected,
      label: context.tr(font.labelKey),
      child: Material(
        color: selected ? tokens.brand : tokens.groundAlt,
        borderRadius: AppRadii.mdAll,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.mdAll,
          child: Container(
            constraints: const BoxConstraints(minHeight: 72),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xs,
              vertical: AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Drawn in its own face, whatever the current choice is.
                // Scaled down to fit rather than pinned: the reader's own text
                // size is theirs to keep, but a third of a card is narrow.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    context.tr('display_font_sample'),
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: font.family,
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                      height: 1.5,
                      color: ink,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  context.tr(font.labelKey),
                  maxLines: 1,
                  style: AppTextStyles.caption(context, color: ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
