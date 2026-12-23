import 'package:flutter/material.dart';

import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../domain/hadith.dart';
import '../pages/hadith_page.dart';

/// One hadith in a list: its opening, its grade and who narrated it.
class HadithRow extends StatelessWidget {
  const HadithRow({super.key, required this.summary});

  final HadithSummary summary;

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final tokens = context.tokens;
    final english = lang != 'ar' && summary.titleEn.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        onTap: () => HadithPage.open(context, summary.id),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                summary.title(lang),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textDirection: english ? TextDirection.ltr : TextDirection.rtl,
                style: AppTextStyles.body(
                  context,
                  fontSize: 15,
                  height: 1.7,
                  color: tokens.ink,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                // Both can run to several lines in the source; a row shows the
                // first, the hadith's page shows all.
                '${summary.grade(lang).split('\n').first} · '
                '${summary.attribution(lang).split('\n').first}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption(context, color: tokens.inkFaint),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
