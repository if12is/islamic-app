import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/arabic_text_block.dart';
import '../../domain/azkar_source.dart';

/// The quiet «رواه مسلم · صحيح» line of a dhikr card; tapping it opens the
/// source and explanation without counting the dhikr.
class ZekrSourceLine extends StatelessWidget {
  const ZekrSourceLine({super.key, required this.source, required this.zekr});

  final AzkarSource source;

  /// The dhikr's own text, shown again in the sheet.
  final String zekr;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final line = source.line(arabic: arabic);
    final label =
        source.wordingOnly
            ? '${context.tr('azkar_source_wording')}: $line'
            : line;

    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _open(context),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 15,
                color: tokens.inkFaint,
              ),
              const SizedBox(width: AppSpacing.sm - 2),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context) {
    AppSheet.show<void>(
      context: context,
      title: context.tr('azkar_source_title'),
      size: AppSheetSize.expandable,
      builder: (_) => _SourceBody(source: source, zekr: zekr),
    );
  }
}

class _SourceBody extends StatelessWidget {
  const _SourceBody({required this.source, required this.zekr});

  final AzkarSource source;
  final String zekr;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final explanation = source.explanationIn(arabic: arabic);

    Widget field(String label, String value) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Text(
        '${context.tr(label)}: $value',
        style: AppTextStyles.caption(context, color: tokens.ink),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ArabicTextBlock(text: zekr),
        field('azkar_source_attribution', source.attributionIn(arabic: arabic)),
        field('azkar_source_grade', source.gradeIn(arabic: arabic)),
        if (source.wordingOnly)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              context.tr('azkar_source_wording_note'),
              style: AppTextStyles.caption(context, color: tokens.goldInk),
            ),
          ),
        if (explanation.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          Text(
            context.tr('azkar_source_explanation'),
            style: AppTextStyles.display(
              context,
              fontSize: 15,
              color: tokens.ink,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            explanation,
            style: AppTextStyles.caption(
              context,
              color: tokens.inkMuted,
              fontSize: 14,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Text(
          context.tr('azkar_source_credit'),
          style: AppTextStyles.caption(context, color: tokens.inkFaint),
        ),
      ],
    );
  }
}
