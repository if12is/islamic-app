import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/app_logger.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../domain/rizq_duas.dart';
import '../widgets/azkar_motion.dart';

/// The provision and debt-relief supplications, each with its wording,
/// virtue, source, and a way to copy it.
class RizqDuasPage extends StatelessWidget {
  const RizqDuasPage({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return AppScaffold(
      title: 'rizq_duas_title',
      showBack: true,
      body: ListView(
        padding: AppScaffold.scrollPaddingOf(context),
        children: [
          StaggerIn(
            index: 0,
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const AppIconTile(
                          Icons.volunteer_activism_outlined,
                          role: AppIconRole.card,
                          tone: AppIconTone.accent,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            context.tr('rizq_duas_intro_title'),
                            style: AppTextStyles.display(
                              context,
                              fontSize: 18,
                              color: tokens.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      context.tr('rizq_duas_intro_text'),
                      style: AppTextStyles.body(
                        context,
                        color: tokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          for (var i = 0; i < RizqDuas.all.length; i++)
            StaggerIn(
              index: i + 1,
              child: Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: _DuaCard(dua: RizqDuas.all[i], position: i + 1),
              ),
            ),
        ],
      ),
    );
  }
}

class _DuaCard extends StatelessWidget {
  const _DuaCard({required this.dua, required this.position});

  final RizqDua dua;
  final int position;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final language = Localizations.localeOf(context).languageCode;

    return AppCard(
      corners: true,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: tokens.gold.withValues(alpha: 0.15),
                borderRadius: AppRadii.pillAll,
              ),
              child: Text(
                AppLocalizations.translate(
                  language,
                  'azkar_dua_n',
                  replacements: {'n': localizeDigits(context, '$position')},
                ),
                style: AppTextStyles.caption(
                  context,
                  fontSize: 12,
                  color: tokens.goldInk,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            dua.textAr,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.start,
            style: AppTextStyles.quran(context, fontSize: 21, height: 1.9),
          ),
          if (dua.textEn.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              dua.textEn,
              textDirection: TextDirection.ltr,
              style: AppTextStyles.body(
                context,
                color: tokens.inkMuted,
                height: 1.6,
              ),
            ),
          ],
          if (dua.virtue.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: tokens.ink.withValues(alpha: 0.05),
                borderRadius: AppRadii.mdAll,
              ),
              child: Text(
                dua.virtue,
                textDirection: TextDirection.rtl,
                style: AppTextStyles.caption(context, color: tokens.inkMuted),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.brand.withValues(alpha: 0.10),
                    borderRadius: AppRadii.pillAll,
                  ),
                  child: Text(
                    dua.reference,
                    textDirection: TextDirection.rtl,
                    style: AppTextStyles.caption(
                      context,
                      fontSize: 11.5,
                      color: tokens.brand,
                    ),
                  ),
                ),
              ),
              const Spacer(),
              AppIconButton(
                icon: Icons.copy_rounded,
                tooltip: context.tr('copy'),
                flat: true,
                size: 44,
                iconSize: 19,
                onPressed: () => _copy(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _copy(BuildContext context) {
    HapticFeedback.selectionClick();
    Clipboard.setData(ClipboardData(text: '${dua.textAr}\n\n${dua.reference}'));
    AppLogger.info('Copied rizq dua ${dua.id}');
    AppToast.show(
      context,
      context.tr('copied'),
      type: AppToastType.success,
      duration: const Duration(seconds: 2),
    );
  }
}
