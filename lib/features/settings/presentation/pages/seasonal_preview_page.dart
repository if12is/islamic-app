import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/seasonal_intro_service.dart';
import '../../../../core/services/seasonal_theme.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/seasonal_banner.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../onboarding/presentation/pages/seasonal_intro_screen.dart';
import '../widgets/staggered_entrance.dart';

/// Wear any season on any day, so the seasonal dressing can be checked before
/// the day it actually arrives.
///
/// Each season is picked one at a time and the whole app changes with it —
/// colours, banner, ornaments — and its opening film can be played on demand.
/// The choice survives a restart on purpose, so it can be tested on a real
/// device; the home screen shows a strip whenever it is on so it cannot be
/// forgotten.
class SeasonalPreviewPage extends ConsumerWidget {
  const SeasonalPreviewPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final override = ref.watch(seasonalOverrideProvider);
    final active = ref.watch(seasonalEventProvider);

    return AppScaffold(
      showBack: true,
      title: 'seasonal_preview',
      body: Builder(
        builder: (context) {
          final tokens = context.tokens;
          final items = <Widget>[
            Text(
              context.tr('seasonal_preview_desc'),
              style: AppTextStyles.caption(context, color: tokens.inkMuted),
            ),
            const SizedBox(height: AppSpacing.lg),
            _option(
              context,
              ref,
              event: null,
              selected: override == null,
              title: context.tr('seasonal_preview_auto'),
              subtitle:
                  active == SeasonalEvent.none
                      ? context.tr('seasonal_preview_auto_none')
                      : context.tr(SeasonalTheme.greetingKey(active)),
            ),
            for (final event in SeasonalEvent.values)
              if (event != SeasonalEvent.none)
                _option(
                  context,
                  ref,
                  event: event,
                  selected: override == event,
                  title: context.tr(SeasonalTheme.greetingKey(event)),
                  subtitle:
                      SeasonalIntroService.assetFor(event) == null
                          ? context.tr('seasonal_preview_no_intro')
                          : context.tr('seasonal_preview_has_intro'),
                ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              context.tr('seasonal_preview_live'),
              style: AppTextStyles.display(
                context,
                fontSize: 17,
                color: tokens.ink,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            SeasonalBanner(event: active, hijriDay: 21),
            if (active == SeasonalEvent.none) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                context.tr('seasonal_preview_auto_none'),
                style: AppTextStyles.caption(context, color: tokens.inkMuted),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            _swatches(context, active),
          ];

          return ListView(
            padding: AppScaffold.scrollPaddingOf(context),
            children: [
              for (var i = 0; i < items.length; i++)
                i < 8 ? StaggeredEntrance(index: i, child: items[i]) : items[i],
            ],
          );
        },
      ),
    );
  }

  Widget _option(
    BuildContext context,
    WidgetRef ref, {
    required SeasonalEvent? event,
    required bool selected,
    required String title,
    required String subtitle,
  }) {
    final tokens = context.tokens;
    final palette = event == null ? null : SeasonalTheme.paletteFor(event);
    final hasIntro =
        event != null && SeasonalIntroService.assetFor(event) != null;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Semantics(
        selected: selected,
        child: AppCard(
          raised: selected,
          accent: selected ? tokens.brand.withValues(alpha: 0.13) : null,
          onTap: () => ref.read(seasonalOverrideProvider.notifier).set(event),
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient:
                          palette == null
                              ? null
                              : LinearGradient(colors: palette.bannerColors),
                      color: palette == null ? tokens.groundAlt : null,
                      border: Border.all(
                        color: palette?.ornament ?? tokens.line,
                        width: 2,
                      ),
                    ),
                    child:
                        palette == null
                            ? Icon(
                              Icons.auto_mode_rounded,
                              size: 20,
                              color: tokens.brand,
                            )
                            : null,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: AppTextStyles.display(
                            context,
                            fontSize: 16,
                            color: tokens.ink,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: AppTextStyles.caption(
                            context,
                            color: tokens.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: AppMotion.fast,
                    child: Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      key: ValueKey(selected),
                      color: selected ? tokens.brand : tokens.inkFaint,
                    ),
                  ),
                ],
              ),
              if (hasIntro) ...[
                const SizedBox(height: AppSpacing.md),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppGlassButton(
                    label: context.tr('seasonal_preview_play'),
                    icon: Icons.play_arrow_rounded,
                    onPressed: () => _playIntro(context, event),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// The colours this season pushes into the theme, so a bad pairing shows up
  /// here rather than on the day itself.
  Widget _swatches(BuildContext context, SeasonalEvent event) {
    final palette = SeasonalTheme.paletteFor(event);
    if (palette == null) {
      return const SizedBox.shrink();
    }

    final entries = <(String, Color)>[
      ('accent', palette.accent),
      ('bright', palette.accentBright),
      ('hero 1', palette.heroGradient.first),
      ('hero 2', palette.heroGradient.last),
      ('bg 1', palette.bannerColors.first),
      ('bg 2', palette.bannerColors.last),
      ('ornament', palette.ornament),
    ];

    final tokens = context.tokens;
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.md,
      children: [
        for (final (label, color) in entries)
          Column(
            children: [
              Container(
                width: 54,
                height: 42,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(AppRadii.xs),
                  border: Border.all(color: tokens.line),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: AppTextStyles.caption(
                  context,
                  fontSize: 11,
                  color: tokens.inkMuted,
                ),
              ),
            ],
          ),
      ],
    );
  }

  void _playIntro(BuildContext context, SeasonalEvent event) {
    final asset = SeasonalIntroService.assetFor(event);
    if (asset == null) {
      return;
    }

    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 200),
        pageBuilder:
            (routeContext, animation, _) => FadeTransition(
              opacity: animation,
              child: SeasonalIntroScreen(
                assetPath: asset,
                event: event,
                onFinished: () => Navigator.of(routeContext).maybePop(),
              ),
            ),
      ),
    );
  }
}
