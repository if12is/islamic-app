import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/seasonal_intro_service.dart';
import '../../../../core/services/seasonal_settings.dart';
import '../../../../core/services/seasonal_theme.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/seasonal_banner.dart';
import '../../../../core/widgets/seasonal_banner_art.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../onboarding/presentation/pages/seasonal_intro_screen.dart';
import '../../../prayer_times/presentation/pages/prayer_settings_page.dart';
import '../widgets/staggered_entrance.dart';

/// Settings → Seasonal look.
///
/// Three modes: **Automatic** (the default for everyone — the app follows the
/// Hijri calendar and changes at the maghrib), **Pinned** (any theme, any time
/// of year, for the person who wants a Ramadan atmosphere in July) and **Off**.
/// Tapping a theme while Automatic previews it here for a few seconds without
/// changing the mode; while Pinned it pins it.
class SeasonalSettingsPage extends ConsumerStatefulWidget {
  const SeasonalSettingsPage({super.key});

  @override
  ConsumerState<SeasonalSettingsPage> createState() =>
      _SeasonalSettingsPageState();
}

class _SeasonalSettingsPageState extends ConsumerState<SeasonalSettingsPage> {
  static const _themes = [
    SeasonalEvent.ramadan,
    SeasonalEvent.lastTenNights,
    SeasonalEvent.eidFitr,
    SeasonalEvent.dhulHijjah,
    SeasonalEvent.eidAdha,
  ];

  SeasonalEvent? _preview;
  Timer? _previewTimer;

  @override
  void dispose() {
    _previewTimer?.cancel();
    super.dispose();
  }

  void _tapTheme(SeasonalEvent event, SeasonalMode mode) {
    if (mode == SeasonalMode.pinned) {
      ref.read(seasonalSettingsProvider.notifier).pin(event);
      return;
    }
    // Automatic or off: look, without changing anything.
    _previewTimer?.cancel();
    setState(() => _preview = event);
    _previewTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) {
        setState(() => _preview = null);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(seasonalSettingsProvider);
    final state = ref.watch(seasonalStateProvider);

    return AppScaffold(
      showBack: true,
      title: 'seasonal_look_title',
      body: Builder(
        builder: (context) {
          final tokens = context.tokens;
          final shown =
              _preview ??
              (state.active
                  ? state.event
                  : (settings.pinned ?? SeasonalEvent.ramadan));
          final previewing = _preview != null;
          final calendar = !previewing && state.active && state.counters;

          final items = <Widget>[
            Text(
              context.tr('seasonal_look_desc'),
              style: AppTextStyles.caption(context, color: tokens.inkMuted),
            ),
            const SizedBox(height: AppSpacing.lg),
            PillSelector<SeasonalMode>(
              value: settings.mode,
              onChanged:
                  (mode) =>
                      ref.read(seasonalSettingsProvider.notifier).setMode(mode),
              options: [
                PillOption(
                  value: SeasonalMode.auto,
                  label: context.tr('seasonal_mode_auto'),
                ),
                PillOption(
                  value: SeasonalMode.pinned,
                  label: context.tr('seasonal_mode_pinned'),
                ),
                PillOption(
                  value: SeasonalMode.off,
                  label: context.tr('seasonal_mode_off'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _StatusLine(settings: settings, state: state),
            const SizedBox(height: AppSpacing.lg),
            if (settings.mode != SeasonalMode.off || previewing) ...[
              Text(
                previewing
                    ? context.tr('seasonal_preview_label')
                    : context.tr('seasonal_live_label'),
                style: AppTextStyles.display(
                  context,
                  fontSize: 16,
                  color: tokens.ink,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SeasonalBanner(
                event: shown,
                phase: calendar ? state.phase : SeasonalPhase.none,
                offSeason: !calendar,
              ),
              if (SeasonalIntroService.assetFor(shown) != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppGlassButton(
                    label: context.tr('seasonal_play_opening'),
                    icon: Icons.play_arrow_rounded,
                    onPressed: () => _playIntro(context, shown),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
            ],
            Text(
              context.tr('seasonal_themes'),
              style: AppTextStyles.display(
                context,
                fontSize: 16,
                color: tokens.ink,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final event in _themes)
              _ThemeTile(
                event: event,
                selected:
                    settings.mode == SeasonalMode.pinned
                        ? settings.pinned == event
                        : (previewing ? _preview == event : false),
                worn: state.event == event && state.active,
                onTap: () => _tapTheme(event, settings.mode),
              ),
            if (settings.mode != SeasonalMode.pinned)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  context.tr('seasonal_tap_preview_hint'),
                  style: AppTextStyles.caption(context, color: tokens.inkFaint),
                ),
              ),
            const SizedBox(height: AppSpacing.xl),
            AppSettingsSection(
              header: context.tr('seasonal_section_look'),
              children: [
                AppSwitchTile(
                  icon: Icons.animation_rounded,
                  title: context.tr('seasonal_animate'),
                  subtitle: context.tr('seasonal_animate_desc'),
                  value: settings.animate,
                  onChanged:
                      (v) => ref
                          .read(seasonalSettingsProvider.notifier)
                          .setAnimate(v),
                ),
                AppSwitchTile(
                  icon: Icons.movie_creation_outlined,
                  title: context.tr('seasonal_opening'),
                  subtitle: context.tr('seasonal_opening_desc'),
                  value: ref.watch(seasonalIntroEnabledProvider),
                  onChanged:
                      (v) => ref
                          .read(seasonalIntroEnabledProvider.notifier)
                          .setEnabled(v),
                ),
                AppSwitchTile(
                  icon: Icons.volume_mute_outlined,
                  title: context.tr('seasonal_quiet'),
                  subtitle: context.tr('seasonal_quiet_desc'),
                  value: settings.intensity == SeasonalIntensity.quiet,
                  onChanged:
                      (v) => ref
                          .read(seasonalSettingsProvider.notifier)
                          .setIntensity(
                            v
                                ? SeasonalIntensity.quiet
                                : SeasonalIntensity.full,
                          ),
                ),
                AppListTile(
                  icon: Icons.calendar_month_rounded,
                  title: context.tr('seasonal_hijri_offset'),
                  subtitle: context.tr('seasonal_hijri_offset_desc'),
                  chevron: true,
                  onTap:
                      () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const PrayerSettingsPage(),
                        ),
                      ),
                ),
              ],
            ),
            AppSettingsSection(
              header: context.tr('seasonal_section_cards'),
              footer: context.tr('seasonal_section_cards_desc'),
              children: [
                for (final chip in SeasonalChip.values)
                  AppSwitchTile(
                    title: context.tr(chip.prefKey),
                    subtitle: context.tr('${chip.prefKey}_desc'),
                    value: settings.chipOn(chip),
                    onChanged:
                        (v) => ref
                            .read(seasonalSettingsProvider.notifier)
                            .setChip(chip, v),
                  ),
              ],
            ),
            Text(
              context.tr('seasonal_precedence_note'),
              style: AppTextStyles.caption(context, color: tokens.inkFaint),
            ),
          ];

          return ListView(
            padding: AppScaffold.scrollPaddingOf(context),
            children: [
              for (var i = 0; i < items.length; i++)
                i < 6 ? StaggeredEntrance(index: i, child: items[i]) : items[i],
            ],
          );
        },
      ),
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

/// "Now: Eid al-Fitr" / "Next: Ramadan in 12 days" / "Pinned: Ramadan".
class _StatusLine extends ConsumerWidget {
  const _StatusLine({required this.settings, required this.state});

  final SeasonalSettings settings;
  final SeasonalState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final offset = ref.watch(
      prayerCalculationSettingsProvider.select((s) => s.hijriOffsetDays),
    );
    final now = ref.watch(seasonalMomentProvider);

    String text;
    switch (settings.mode) {
      case SeasonalMode.off:
        text = context.tr('seasonal_status_off');
      case SeasonalMode.pinned:
        text = context
            .tr('seasonal_status_pinned')
            .replaceAll(
              '{name}',
              context.tr(
                SeasonalTheme.nameKey(settings.pinned ?? SeasonalEvent.ramadan),
              ),
            );
      case SeasonalMode.auto:
        if (state.calendarEvent != SeasonalEvent.none) {
          text = context
              .tr('seasonal_status_now')
              .replaceAll(
                '{name}',
                context.tr(SeasonalTheme.nameKey(state.calendarEvent)),
              );
        } else {
          final next = SeasonalUpcoming.after(now, offsetDays: offset);
          text =
              next == null
                  ? context.tr('seasonal_status_none')
                  : context
                      .tr('seasonal_status_next')
                      .replaceAll(
                        '{name}',
                        context.tr(SeasonalTheme.nameKey(next.event)),
                      )
                      .replaceAll(
                        '{days}',
                        localizeDigits(context, '${next.days}'),
                      );
        }
    }
    return Text(
      text,
      style: AppTextStyles.body(
        context,
        fontSize: 14,
        color: tokens.ink,
      ).copyWith(fontWeight: FontWeight.w600),
    );
  }
}

/// One theme in the picker: a miniature of its banner, its name and what it
/// covers.
class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.event,
    required this.selected,
    required this.worn,
    required this.onTap,
  });

  final SeasonalEvent event;
  final bool selected;
  final bool worn;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final palette = SeasonalTheme.paletteFor(event)!;
    final mode = palette.of(dark: tokens.isDark);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Semantics(
        selected: selected,
        button: true,
        child: AppCard(
          raised: selected,
          accent: selected ? tokens.brand.withValues(alpha: 0.13) : null,
          onTap: onTap,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadii.sm),
                child: SizedBox(
                  width: 96,
                  height: 52,
                  child: CustomPaint(
                    painter: _ThumbPainter(
                      event: event,
                      a: mode.bannerA,
                      b: mode.bannerB,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(SeasonalTheme.nameKey(event)),
                      style: AppTextStyles.display(
                        context,
                        fontSize: 16,
                        color: tokens.ink,
                      ),
                    ),
                    Text(
                      context.tr('${SeasonalTheme.nameKey(event)}_when'),
                      style: AppTextStyles.caption(
                        context,
                        color: tokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (worn && !selected)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: Icon(
                    Icons.circle,
                    size: 9,
                    color: palette.tag,
                    semanticLabel: context.tr('seasonal_worn_now'),
                  ),
                ),
              AnimatedSwitcher(
                duration: AppMotion.fast,
                child: Icon(
                  selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                  key: ValueKey(selected),
                  color: selected ? tokens.brand : tokens.inkFaint,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter({required this.event, required this.a, required this.b});

  final SeasonalEvent event;
  final Color a;
  final Color b;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [a, b],
        ).createShader(rect),
    );
    final scale = size.width / 230;
    canvas
      ..save()
      ..scale(scale)
      ..drawPicture(SeasonalBannerArt.picture(event))
      ..restore();
  }

  @override
  bool shouldRepaint(_ThumbPainter old) =>
      old.event != event || old.a != a || old.b != b;
}
