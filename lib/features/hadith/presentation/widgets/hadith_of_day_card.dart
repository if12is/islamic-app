import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassSurfaceStyle, InheritedGlassSurfaceStyle;

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/photo_card_background.dart';
import '../../domain/hadith.dart';
import '../pages/hadith_library_page.dart';
import '../pages/hadith_page.dart';
import '../providers/hadith_providers.dart';
import 'hadith_text.dart';

/// «حديث اليوم» on Home, dressed like the verse of the day above it.
class HadithOfDayCard extends ConsumerWidget {
  const HadithOfDayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(hadithOfDayProvider);
    // The library is bundled, so a failure here is a broken install: show
    // nothing rather than an apology on the first screen.
    if (today.hasError || (today.hasValue && today.value == null)) {
      return const SizedBox.shrink();
    }
    final hadith = today.value;
    final tokens = context.tokens;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: context.tr('hadith_of_day')),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: AppRadii.lgAll,
            boxShadow: AppShadows.soft(tokens.ink),
          ),
          child: PhotoCardBackground(
            photo: CardPhoto.dusk,
            child: InheritedGlassSurfaceStyle(
              surfaceStyle: GlassSurfaceStyle.solid,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap:
                      hadith == null
                          ? null
                          : () => HadithPage.open(context, hadith.summary.id),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.sm,
                      AppSpacing.lg,
                      AppSpacing.md,
                    ),
                    child:
                        hadith == null
                            ? const SizedBox(height: 180)
                            : _Body(hadith: hadith),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.hadith});

  final Hadith hadith;

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final summary = hadith.summary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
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
                  color: PhotoCardBackground.ink.withValues(alpha: 0.16),
                  borderRadius: AppRadii.pillAll,
                ),
                child: Text(
                  summary.grade(lang),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption(
                    context,
                    color: PhotoCardBackground.ink,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const Spacer(),
            GhostIconButton(
              icon: Icons.copy_rounded,
              color: PhotoCardBackground.inkMuted,
              tooltip: context.tr('copy'),
              onTap: () async {
                await Clipboard.setData(
                  ClipboardData(text: hadith.shareText(lang)),
                );
                if (context.mounted) {
                  AppToast.show(
                    context,
                    context.tr('hadith_copied'),
                    type: AppToastType.success,
                  );
                }
              },
            ),
            GhostIconButton(
              icon: Icons.local_library_outlined,
              color: PhotoCardBackground.inkMuted,
              tooltip: context.tr('hadith_library'),
              onTap: () => HadithLibraryPage.open(context),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        HadithText(
          hadith,
          fontSize: 23,
          color: PhotoCardBackground.ink,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          '${summary.attribution(lang)} · $kHadithSource',
          textAlign: TextAlign.center,
          style: AppTextStyles.caption(
            context,
            color: PhotoCardBackground.inkMuted,
          ),
        ),
      ],
    );
  }
}
