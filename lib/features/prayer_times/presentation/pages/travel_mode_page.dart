import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/prayer_calculation_service.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_cards.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../domain/travel.dart';
import '../providers/travel_provider.dart';

/// Travel mode: what changes about the prayers, and where the times are for.
///
/// The app measures the distance and says what it measured. It does not decide
/// that someone is a traveller — that turns on the intention to travel and the
/// intention to stay, neither of which a phone can read, and both of which
/// change the ruling. So the switch stays in the user's hand and the screen's
/// job is to give them the two facts they need to work it: how far they are,
/// and what shortening actually means.
class TravelModePage extends ConsumerWidget {
  const TravelModePage({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const TravelModePage()));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final settings = ref.watch(travelProvider);
    final assessment = ref.watch(travelAssessmentProvider);
    final language = Localizations.localeOf(context).languageCode;
    final here = ref.watch(locationLabelProvider).value ?? '';

    return AppScaffold(
      title: 'travel_mode',
      showBack: true,
      body: Builder(
        builder:
            (context) => ListView(
              padding: AppScaffold.scrollPaddingOf(context),
              children: [
                _DistanceCard(assessment: assessment, here: here),
                const SizedBox(height: AppSpacing.lg),

                AppSettingsSection(
                  children: [
                    AppSwitchTile(
                      icon: Icons.flight_takeoff_rounded,
                      title: context.tr('travel_switch'),
                      subtitle: context.tr('travel_switch_desc'),
                      value: settings.travelling,
                      onChanged:
                          (value) => ref
                              .read(travelProvider.notifier)
                              .setTravelling(value),
                    ),
                    if (settings.travelling && (settings.daysAway ?? 0) >= 4)
                      // Not an instruction to stop shortening — the four days
                      // run from an intention to reside, and someone still
                      // moving is still travelling. It is a question worth
                      // putting, because a switch left on is a switch nobody
                      // thinks about again.
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: HintPill(
                          icon: Icons.schedule_rounded,
                          tone: HintTone.accent,
                          text: AppLocalizations.translate(
                            language,
                            'travel_days_note',
                            replacements: {
                              'days': localizeDigits(
                                context,
                                '${settings.daysAway}',
                              ),
                            },
                          ),
                        ),
                      ),
                  ],
                ),

                SectionHeader(
                  title: context.tr('travel_home'),
                  subtitle: context.tr('travel_home_desc'),
                ),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const AppIconTile(
                            Icons.home_rounded,
                            role: AppIconRole.row,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Text(
                              settings.homeLabel.isEmpty
                                  ? context.tr('travel_home_unset')
                                  : settings.homeLabel,
                              style: AppTextStyles.body(
                                context,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                height: 1.5,
                                color:
                                    settings.homeLabel.isEmpty
                                        ? tokens.inkMuted
                                        : tokens.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: AppGlassButton(
                          label: context.tr('travel_set_home'),
                          icon: Icons.my_location_rounded,
                          onPressed:
                              () =>
                                  ref
                                      .read(travelProvider.notifier)
                                      .setHomeToCurrent(),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                SectionHeader(
                  title: context.tr('travel_threshold'),
                  subtitle: context.tr('travel_threshold_desc'),
                ),
                PillSelector<double>(
                  value: settings.thresholdKm,
                  onChanged:
                      (value) =>
                          ref.read(travelProvider.notifier).setThreshold(value),
                  options: [
                    for (final km in TravelDistance.choices)
                      PillOption(
                        value: km,
                        label: localizeDigits(
                          context,
                          '${_km(km)} ${context.tr('unit_km')}',
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                SectionHeader(title: context.tr('travel_what_changes')),
                const _RulingCard(),
                const SizedBox(height: AppSpacing.lg),

                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                  ),
                  child: Text(
                    context.tr('travel_disclaimer'),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.inkMuted,
                    ),
                  ),
                ),
              ],
            ),
      ),
    );
  }

  static String _km(double value) =>
      value == value.roundToDouble()
          ? '${value.round()}'
          : value.toStringAsFixed(1);
}

class _DistanceCard extends StatelessWidget {
  const _DistanceCard({required this.assessment, required this.here});

  final TravelAssessment assessment;
  final String here;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final language = Localizations.localeOf(context).languageCode;

    if (!assessment.hasHome) {
      return AppCard(
        child: Row(
          children: [
            const AppIconTile(Icons.home_work_outlined, role: AppIconRole.row),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                context.tr('travel_no_home_yet'),
                style: AppTextStyles.body(context, fontSize: 14, height: 1.6),
              ),
            ),
          ],
        ),
      );
    }

    final distance = assessment.distanceKm;
    final beyond = assessment.beyondThreshold;
    final ratio =
        assessment.thresholdKm <= 0
            ? 0.0
            : (distance / assessment.thresholdKm).clamp(0.0, 1.0);

    return AppCard(
      corners: true,
      // A tint, not the solid gold: `accent` replaces the card colour outright,
      // and the ink on this card is sized for a surface, not for a gold field.
      accent:
          beyond
              ? Color.alphaBlend(
                tokens.gold.withValues(alpha: tokens.isDark ? 0.18 : 0.16),
                tokens.surface,
              )
              : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.place_rounded, size: 16, color: tokens.brand),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  here.isEmpty ? context.tr('travel_current_place') : here,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption(
                    context,
                    color: tokens.inkMuted,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: distance),
                duration: AppMotion.slow,
                curve: AppMotion.enter,
                builder:
                    (context, value, _) => Text(
                      localizeDigits(
                        context,
                        value < 10
                            ? value.toStringAsFixed(1)
                            : '${value.round()}',
                      ),
                      style: AppTextStyles.display(
                        context,
                        fontSize: 46,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  context.tr('travel_km_from_home'),
                  style: AppTextStyles.caption(
                    context,
                    color: tokens.inkMuted,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          // How far along the way to the threshold: the bar is the answer to
          // "am I a traveller yet" for anyone who does not read numbers.
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: ratio),
            duration: AppMotion.slow,
            curve: AppMotion.enter,
            builder:
                (context, value, _) =>
                    AppProgress.linear(value: value, height: 8, minWidth: 120),
          ),
          const SizedBox(height: AppSpacing.md),
          HintPill(
            icon:
                beyond
                    ? Icons.flight_takeoff_rounded
                    : Icons.home_work_outlined,
            tone: beyond ? HintTone.accent : HintTone.neutral,
            text:
                beyond
                    ? context.tr('travel_beyond_threshold')
                    : AppLocalizations.translate(
                      language,
                      'travel_within_threshold',
                      replacements: {
                        'remaining': localizeDigits(
                          context,
                          assessment.remainingKm < 10
                              ? assessment.remainingKm.toStringAsFixed(1)
                              : '${assessment.remainingKm.round()}',
                        ),
                      },
                    ),
          ),
        ],
      ),
    );
  }
}

/// What shortening and joining mean, prayer by prayer.
class _RulingCard extends StatelessWidget {
  const _RulingCard();

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        children: [
          for (final id in PrayerIds.obligatory) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 2),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(
                      context.tr(id),
                      style: AppTextStyles.body(
                        context,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        height: 1.4,
                      ),
                    ),
                  ),
                  Expanded(flex: 4, child: _Rakaat(id: id)),
                  Expanded(
                    flex: 4,
                    child: Text(
                      _joinText(context, id),
                      textAlign: TextAlign.end,
                      style: AppTextStyles.caption(
                        context,
                        color: tokens.inkMuted,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (id != PrayerIds.obligatory.last)
              Divider(height: 1, color: tokens.line.withValues(alpha: 0.6)),
          ],
        ],
      ),
    );
  }

  static String _joinText(BuildContext context, String id) {
    final partner = TravelRuling.joinPartner(id);
    if (partner == null) {
      return context.tr('travel_no_join');
    }
    return '${context.tr('travel_joins_with')} ${context.tr(partner)}';
  }
}

/// "4 → 2" for a prayer that is shortened, "3" for one that is not.
class _Rakaat extends StatelessWidget {
  const _Rakaat({required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final home = TravelRuling.rakaatAtHome(id);
    final away = TravelRuling.rakaatTravelling(id);
    final unit = context.tr('rakaat');
    final shortened =
        TravelRuling.changeFor(id) == TravelPrayerChange.shortened;

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color:
              shortened
                  ? tokens.brand.withValues(alpha: 0.14)
                  : Colors.transparent,
          borderRadius: AppRadii.pillAll,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          child: Text(
            localizeDigits(
              context,
              home == away
                  ? '$home $unit · ${context.tr('travel_unchanged')}'
                  : '$home ${Directionality.of(context) == TextDirection.rtl ? '←' : '→'} $away $unit',
            ),
            style: AppTextStyles.caption(
              context,
              color: shortened ? tokens.brand : tokens.inkMuted,
              fontSize: 12.5,
              height: 1.5,
            ).copyWith(fontWeight: shortened ? FontWeight.w700 : null),
          ),
        ),
      ),
    );
  }
}
