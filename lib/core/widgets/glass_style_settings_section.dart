import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/providers/glass_settings_provider.dart';
import '../localization/app_localizations.dart';
import '../theme/app_text_styles.dart';
import '../theme/design_tokens.dart';
import '../theme/glass_settings.dart';
import '../theme/slow_phone_glass.dart';
import 'app_cards.dart';
import 'app_controls.dart';
import 'app_section.dart';
import 'glass_container.dart';
import 'refresh_rate_card.dart';

/// The ready-to-embed "Liquid glass" settings block: quality mode, style,
/// intensity, reduce transparency, a live preview, and a reset.
///
/// Drop it into any list — it carries its own spacing and needs no arguments:
///
/// ```dart
/// ListView(
///   padding: AppScaffold.scrollPaddingOf(context),
///   children: const [GlassStyleSettingsSection()],
/// )
/// ```
///
/// Every control writes through `glassSettingsProvider`, which `AppGlassScope`
/// turns into the package theme, so the whole app (and the preview here)
/// changes the moment a control moves. Choices persist under `glass_*` keys.
class GlassStyleSettingsSection extends ConsumerWidget {
  const GlassStyleSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final settings = ref.watch(glassSettingsProvider);
    final notifier = ref.read(glassSettingsProvider.notifier);
    final percent = (settings.intensity * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Heading(
          title: context.tr('glass_section_title'),
          subtitle: context.tr('glass_section_desc'),
        ),
        const _GlassPreview(),
        const SizedBox(height: AppSpacing.lg),
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _RowTitle(context.tr('glass_quality')),
              const SizedBox(height: AppSpacing.sm),
              PillSelector<GlassQualityMode>(
                compact: true,
                scrollable: true,
                value: settings.quality,
                options: [
                  for (final mode in GlassQualityMode.values)
                    PillOption(value: mode, label: context.tr(mode.labelKey)),
                ],
                onChanged: notifier.setQuality,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                context.tr('${settings.quality.labelKey}_desc'),
                style: AppTextStyles.caption(context, color: tokens.inkFaint),
              ),
              if (SlowPhoneGlass.supported &&
                  !settings.isSolid &&
                  settings.quality != GlassQualityMode.premium)
                const _SlowPhoneRow(),
              const SizedBox(height: AppSpacing.xl),
              _RowTitle(context.tr('glass_style')),
              const SizedBox(height: AppSpacing.sm),
              PillSelector<GlassStyleMode>(
                compact: true,
                scrollable: false,
                value: settings.style,
                options: [
                  for (final mode in GlassStyleMode.values)
                    PillOption(value: mode, label: context.tr(mode.labelKey)),
                ],
                onChanged: notifier.setStyle,
              ),
              const SizedBox(height: AppSpacing.xl),
              Row(
                children: [
                  Expanded(child: _RowTitle(context.tr('glass_intensity'))),
                  Text(
                    '$percent%',
                    style: AppTextStyles.caption(
                      context,
                      fontSize: 13,
                      color: settings.isSolid ? tokens.inkFaint : tokens.brand,
                    ).copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              Text(
                context.tr('glass_intensity_desc'),
                style: AppTextStyles.caption(context, color: tokens.inkFaint),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppSlider(
                value: settings.intensity,
                min: GlassSettings.minIntensity,
                max: GlassSettings.maxIntensity,
                divisions: 8,
                onChanged: settings.isSolid ? null : notifier.setIntensity,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              AppSwitchTile(
                icon: Icons.blur_off_rounded,
                title: context.tr('glass_reduce_transparency'),
                subtitle: context.tr('glass_reduce_transparency_desc'),
                value: settings.reduceTransparency,
                onChanged: notifier.setReduceTransparency,
              ),
              Divider(
                height: 1,
                indent: AppSpacing.lg,
                endIndent: AppSpacing.lg,
                color: tokens.line.withValues(alpha: 0.6),
              ),
              AppListTile(
                icon: Icons.restart_alt_rounded,
                title: context.tr('glass_reset'),
                onTap: notifier.reset,
              ),
            ],
          ),
        ),
        const RefreshRateCard(),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }
}

/// The reader's say over [SlowPhoneGlass], and whether it has acted here.
class _SlowPhoneRow extends StatelessWidget {
  const _SlowPhoneRow();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: ListenableBuilder(
        listenable: Listenable.merge([
          SlowPhoneGlass.allowed,
          SlowPhoneGlass.lightened,
        ]),
        builder:
            (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _RowTitle(context.tr('glass_auto_lighten')),
                    ),
                    AppSwitch(
                      value: SlowPhoneGlass.allowed.value,
                      onChanged: SlowPhoneGlass.setAllowed,
                      semanticLabel: context.tr('glass_auto_lighten'),
                    ),
                  ],
                ),
                if (SlowPhoneGlass.lightened.value)
                  Text(
                    context.tr('glass_lightened'),
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.goldInk,
                    ),
                  ),
              ],
            ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTextStyles.display(
              context,
              fontSize: 19,
              color: tokens.ink,
            ),
          ),
          Text(
            subtitle,
            style: AppTextStyles.caption(context, color: tokens.inkFaint),
          ),
        ],
      ),
    );
  }
}

class _RowTitle extends StatelessWidget {
  const _RowTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: AppTextStyles.body(
      context,
      fontSize: 15,
      fontWeight: FontWeight.w700,
      height: 1.5,
      color: context.tokens.ink,
    ),
  );
}

/// What the glass looks like right now: floating glass over the brand's colour
/// pools, so a change in a control above is visible without leaving the page.
class _GlassPreview extends StatelessWidget {
  const _GlassPreview();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return ClipRRect(
      borderRadius: AppRadii.lgAll,
      child: SizedBox(
        height: 132,
        child: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: tokens.groundAlt)),
            PositionedDirectional(
              start: -30,
              top: -40,
              child: _Pool(
                color: tokens.gold.withValues(alpha: 0.55),
                size: 170,
              ),
            ),
            PositionedDirectional(
              end: -20,
              bottom: -50,
              child: _Pool(
                color: tokens.brand.withValues(alpha: 0.6),
                size: 190,
              ),
            ),
            Center(
              child: GlassContainer(
                borderRadius: AppRadii.pill,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl,
                  vertical: AppSpacing.md,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      color: tokens.brand,
                      size: 20,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      context.tr('glass_section_title'),
                      style: AppTextStyles.display(
                        context,
                        fontSize: 16,
                        color: tokens.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pool extends StatelessWidget {
  const _Pool({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
      ),
    );
  }
}
