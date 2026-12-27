import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/providers/refresh_rate_provider.dart';
import '../localization/app_localizations.dart';
import '../services/display_service.dart';
import '../theme/app_text_styles.dart';
import '../theme/design_tokens.dart';
import '../utils/arabic_numerals.dart';
import 'app_cards.dart';
import 'app_section.dart';

/// Smoothness against battery, shown only on a screen that can run faster than
/// 60 Hz and can also be held there.
class RefreshRateCard extends ConsumerWidget {
  const RefreshRateCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rates = ref.watch(displayRefreshRatesProvider).value ?? const [];
    if (!rates.any((rate) => rate > 61) || !rates.any((rate) => rate <= 61)) {
      return const SizedBox.shrink();
    }
    final tokens = context.tokens;
    final fastest = rates.reduce((a, b) => a > b ? a : b);
    String label(int rate) =>
        '${localizeDigits(context, '$rate')} ${context.tr('refresh_rate_unit')}';

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('refresh_rate_title'),
              style: AppTextStyles.body(
                context,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                height: 1.5,
                color: tokens.ink,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            PillSelector<RefreshRateMode>(
              compact: true,
              scrollable: false,
              value: ref.watch(refreshRateProvider),
              options: [
                PillOption(
                  value: RefreshRateMode.highest,
                  label: label(fastest),
                ),
                PillOption(value: RefreshRateMode.sixty, label: label(60)),
              ],
              onChanged: ref.read(refreshRateProvider.notifier).setMode,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              context.tr('refresh_rate_desc'),
              style: AppTextStyles.caption(context, color: tokens.inkFaint),
            ),
          ],
        ),
      ),
    );
  }
}
