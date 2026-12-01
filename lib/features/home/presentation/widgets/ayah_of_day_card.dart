import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart'
    show GlassSurfaceStyle, InheritedGlassSurfaceStyle;

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_overlays.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/photo_card_background.dart';
import '../providers/ayah_provider.dart';

/// The verse of the day, as a quiet card rather than a shouting one: the
/// verse in the Mushaf face on a photograph under a deep scrim, the surah and
/// number on a chip, and the two things you may want to do with it.
class AyahOfDayCard extends ConsumerWidget {
  const AyahOfDayCard({super.key});

  static String _cleanSurahName(String raw) =>
      raw.replaceFirst('سُورَةُ ', '').replaceFirst('سورة ', '');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ayahAsync = ref.watch(dailyAyahProvider);

    final tokens = context.tokens;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: AppRadii.lgAll,
        boxShadow: AppShadows.soft(tokens.ink),
      ),
      child: PhotoCardBackground(
        photo: CardPhoto.ayah,
        child: InheritedGlassSurfaceStyle(
          surfaceStyle: GlassSurfaceStyle.solid,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: AnimatedSize(
              duration: AppMotion.base,
              curve: AppMotion.enter,
              alignment: Alignment.topCenter,
              child: AnimatedSwitcher(
                duration: AppMotion.base,
                switchInCurve: AppMotion.enter,
                child: KeyedSubtree(
                  key: ValueKey<Object>(
                    ayahAsync.when(
                      skipLoadingOnReload: true,
                      data: (data) => data['number'] ?? data['text'] ?? 'data',
                      loading: () => 'loading',
                      error: (_, _) => 'error',
                    ),
                  ),
                  child: ayahAsync.when(
                    skipLoadingOnReload: true,
                    loading: () => const _AyahSkeleton(),
                    error:
                        (_, _) => _AyahError(
                          onShuffle:
                              () =>
                                  ref
                                      .read(dailyAyahIndexProvider.notifier)
                                      .shuffle(),
                          onRetry: () => ref.invalidate(dailyAyahProvider),
                        ),
                    data: (ayahData) => _AyahBody(data: ayahData),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AyahBody extends ConsumerWidget {
  const _AyahBody({required this.data});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = (data['text'] as String? ?? '').trim();
    final numberInSurah = data['numberInSurah'] as int? ?? 1;
    final surahMap =
        data['surah'] is Map<String, dynamic>
            ? data['surah'] as Map<String, dynamic>
            : const <String, dynamic>{};
    final surahNameAr = AyahOfDayCard._cleanSurahName(
      surahMap['name'] as String? ?? '',
    );
    final surahNameEn = surahMap['englishName'] as String? ?? '';
    final label =
        context.isAppRtl
            ? '$surahNameAr · ${localizeDigits(context, '$numberInSurah')}'
            : '$surahNameEn · $numberInSurah';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: PhotoCardBackground.ink.withValues(alpha: 0.16),
                borderRadius: AppRadii.pillAll,
              ),
              child: Text(
                label,
                style: AppTextStyles.caption(
                  context,
                  color: PhotoCardBackground.ink,
                  fontSize: 12.5,
                ).copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const Spacer(),
            GhostIconButton(
              icon: Icons.copy_rounded,
              color: PhotoCardBackground.inkMuted,
              tooltip: context.tr('copy'),
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: '$text\n$label'));
                if (context.mounted) {
                  AppToast.show(
                    context,
                    context.tr('home_ayah_copied'),
                    type: AppToastType.success,
                  );
                }
              },
            ),
            GhostIconButton(
              icon: Icons.shuffle_rounded,
              color: PhotoCardBackground.inkMuted,
              tooltip: context.tr('random_ayah'),
              onTap: () => ref.read(dailyAyahIndexProvider.notifier).shuffle(),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Text(
            text,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: AppTextStyles.quran(
              context,
              fontSize: 25,
              height: 2.0,
              color: PhotoCardBackground.ink,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
      ],
    );
  }
}

class _AyahSkeleton extends StatelessWidget {
  const _AyahSkeleton();

  @override
  Widget build(BuildContext context) {
    final wash = PhotoCardBackground.ink.withValues(alpha: 0.18);

    Widget bar(double? width) => Container(
      width: width,
      height: 14,
      margin: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(color: wash, borderRadius: AppRadii.pillAll),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        children: [
          bar(96),
          bar(double.infinity),
          bar(double.infinity),
          bar(150),
        ],
      ),
    );
  }
}

/// The verse comes from the network. Offline, say so plainly and offer the two
/// things that can be done about it.
class _AyahError extends StatelessWidget {
  const _AyahError({required this.onShuffle, required this.onRetry});

  final VoidCallback onShuffle;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        children: [
          Icon(
            Icons.menu_book_rounded,
            size: 28,
            color: PhotoCardBackground.ink,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            context.tr('error_loading_ayah'),
            textAlign: TextAlign.center,
            style: AppTextStyles.body(
              context,
              fontSize: 14,
              color: PhotoCardBackground.inkMuted,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            children: [
              AppGlassButton(
                label: context.tr('retry'),
                icon: Icons.refresh_rounded,
                style: AppButtonStyle.glass,
                onPressed: onRetry,
              ),
              AppGlassButton(
                label: context.tr('random_ayah'),
                icon: Icons.shuffle_rounded,
                style: AppButtonStyle.glass,
                onPressed: onShuffle,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
