import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/seasonal_theme.dart';
import '../../../../core/theme/design_seasons.dart';
import '../../../../core/widgets/seasonal_decor.dart';
import '../../../../core/services/notification_scheduler.dart';
import '../../../../core/services/prayer_calculation_service.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../prayer_times/presentation/pages/hijri_calendar_page.dart';
import '../../../prayer_times/presentation/widgets/imsakiya_table.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/widgets/seasonal_ornaments.dart';

/// Ramadan only: which day it is, how long until imsak or iftar, and a
/// tarawih check-in.
///
/// The card appears on its own when the month turns and disappears when it
/// ends — no setting to find, nothing to switch on.
class RamadanCard extends ConsumerStatefulWidget {
  const RamadanCard({
    super.key,
    this.phase = SeasonalPhase.none,
    this.offSeason = false,
  });

  /// Where the calendar is (the day of Ramadan comes from here, so the card
  /// turns over at the maghrib with the rest of the season).
  final SeasonalPhase phase;

  /// A Ramadan theme worn in another month: the card becomes "today's iftar"
  /// — still useful for a Monday or Thursday fast — with no day count and no
  /// tarawih check-in.
  final bool offSeason;

  @override
  ConsumerState<RamadanCard> createState() => _RamadanCardState();
}

class _RamadanCardState extends ConsumerState<RamadanCard> {
  Timer? _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  static String _tarawihKey(DateTime date) =>
      'tarawih_${date.year}-${date.month}-${date.day}';

  bool get _tarawihDone => appPreferences.getBool(_tarawihKey(_now)) ?? false;

  Future<void> _toggleTarawih() async {
    await appPreferences.setBool(_tarawihKey(_now), !_tarawihDone);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(prayerCalculationSettingsProvider);
    final offSeason = widget.offSeason;

    final tokens = context.tokens;
    final location = ref.watch(currentLocationCoordinatesProvider);
    final method = ref.watch(prayerMethodProvider);
    final languageCode = Localizations.localeOf(context).languageCode;
    // The card wears the season's own second hue (night indigo), not the green.
    final seasonHue =
        (SeasonalTheme.paletteFor(SeasonalDecorScope.of(context)) ??
                SeasonalPalette.ramadan)
            .of(dark: tokens.isDark)
            .accent2;
    final isLastTen = !offSeason && widget.phase.hijriDay >= 21;
    final day = widget.phase.hijriDay;

    final card = Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg + 4,
        AppSpacing.xl + 6,
        AppSpacing.lg + 4,
        AppSpacing.lg + 4,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            seasonHue.withValues(alpha: tokens.isDark ? 0.24 : 0.13),
            tokens.surface,
          ],
        ),
        borderRadius: AppRadii.lgAll,
        border: Border.all(
          color:
              isLastTen
                  ? tokens.gold
                  : tokens.glassEdge.withValues(
                    alpha: tokens.isDark ? 0.14 : 0.6,
                  ),
          width: isLastTen ? 1.5 : 1,
        ),
        boxShadow: AppShadows.soft(tokens.ink),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.nightlight_round, color: tokens.goldInk),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  offSeason
                      ? context.tr('seasoncard_iftar_today')
                      : AppLocalizations.translate(
                        languageCode,
                        'ramadan_day',
                        replacements: {
                          'day': localizeDigitsFor(languageCode, '$day'),
                        },
                      ),
                  style: AppTextStyles.display(
                    context,
                    fontSize: 18,
                    color: tokens.ink,
                  ),
                ),
              ),
              if (isLastTen)
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: tokens.gold.withValues(alpha: 0.22),
                      borderRadius: AppRadii.pillAll,
                    ),
                    child: Text(
                      context.tr('event_last_ten'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption(
                        context,
                        color: tokens.goldInk,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          location.when(
            loading:
                () => const SizedBox(
                  height: 40,
                  child: Center(child: AppProgress.circular()),
                ),
            error: (_, _) => const SizedBox.shrink(),
            data: (coordinates) {
              final day = PrayerCalculationService.computeDay(
                latitude: coordinates.latitude,
                longitude: coordinates.longitude,
                method: method,
                date: _now,
                settings: settings,
              );
              final fajr = day.timeOf(PrayerIds.fajr)!;
              final maghrib = day.timeOf(PrayerIds.maghrib)!;

              final beforeFajr = _now.isBefore(fajr);
              final fasting = !beforeFajr && _now.isBefore(maghrib);

              final target =
                  fasting
                      ? maghrib
                      : beforeFajr
                      ? fajr.subtract(
                        const Duration(
                          minutes: ImsakiyaTable.imsakOffsetMinutes,
                        ),
                      )
                      : fajr
                          .add(const Duration(days: 1))
                          .subtract(
                            const Duration(
                              minutes: ImsakiyaTable.imsakOffsetMinutes,
                            ),
                          );

              final remaining = target.difference(_now);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fasting
                        ? context.tr('ramadan_until_iftar')
                        : context.tr('ramadan_until_imsak'),
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatRemaining(remaining, languageCode),
                    style: AppTextStyles.display(
                      context,
                      fontSize: 28,
                      color: tokens.ink,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      _timeChip(
                        context,
                        label: context.tr('imsak'),
                        value: NotificationPlanner.formatClock(
                          fajr.subtract(
                            const Duration(
                              minutes: ImsakiyaTable.imsakOffsetMinutes,
                            ),
                          ),
                          languageCode,
                        ),
                      ),
                      _timeChip(
                        context,
                        label: context.tr('iftar'),
                        value: NotificationPlanner.formatClock(
                          maghrib,
                          languageCode,
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
          if (!offSeason) ...[
            Divider(height: 26, color: tokens.ink.withValues(alpha: 0.08)),
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('tarawih_tonight'),
                    style: AppTextStyles.body(
                      context,
                      fontSize: 14,
                      color: tokens.ink,
                    ),
                  ),
                ),
                AppChip(
                  selected: _tarawihDone,
                  onChanged: (_) => _toggleTarawih(),
                  icon:
                      _tarawihDone
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                  label:
                      _tarawihDone
                          ? context.tr('tarawih_done')
                          : context.tr('tarawih_mark'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppGlassButton(
              style: AppButtonStyle.quiet,
              icon: Icons.calendar_month_rounded,
              label: context.tr('imsakiya'),
              onPressed:
                  () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const HijriCalendarPage(),
                    ),
                  ),
            ),
          ),
        ],
      ),
    );

    // The khayamiya band that dresses every Ramadan card.
    return Stack(
      children: [
        card,
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 12,
          child: ExcludeSemantics(
            child: IgnorePointer(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadii.lg),
                ),
                child: CustomPaint(painter: _KhayamiyaBand()),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _timeChip(
    BuildContext context, {
    required String label,
    required String value,
  }) {
    final tokens = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: tokens.surface.withValues(alpha: tokens.isDark ? 0.45 : 0.7),
        borderRadius: AppRadii.smAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption(context, color: tokens.inkMuted),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.body(
                context,
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: tokens.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatRemaining(Duration remaining, String languageCode) {
    if (remaining.isNegative) {
      return '00:00';
    }
    final hours = remaining.inHours.toString().padLeft(2, '0');
    final minutes = (remaining.inMinutes % 60).toString().padLeft(2, '0');
    return localizeDigitsFor(languageCode, '$hours:$minutes');
  }
}

class _KhayamiyaBand extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) =>
      Orn.khayamiya(canvas, size.width, size.height);

  @override
  bool shouldRepaint(_KhayamiyaBand old) => false;
}
