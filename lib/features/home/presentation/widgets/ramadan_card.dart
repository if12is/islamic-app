import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/services/hijri_service.dart';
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

/// Ramadan only: which day it is, how long until imsak or iftar, and a
/// tarawih check-in.
///
/// The card appears on its own when the month turns and disappears when it
/// ends — no setting to find, nothing to switch on.
class RamadanCard extends ConsumerStatefulWidget {
  const RamadanCard({super.key});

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
    final hijri = HijriService.fromGregorian(
      _now,
      offsetDays: settings.hijriOffsetDays,
    );

    if (!HijriService.isRamadan(hijri.hMonth)) {
      return const SizedBox.shrink();
    }

    final tokens = context.tokens;
    final location = ref.watch(currentLocationCoordinatesProvider);
    final method = ref.watch(prayerMethodProvider);
    final languageCode = Localizations.localeOf(context).languageCode;
    final isLastTen = HijriService.isLastTenOfRamadan(hijri.hMonth, hijri.hDay);

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.lg),
      padding: const EdgeInsets.all(AppSpacing.lg + 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            tokens.brand.withValues(alpha: tokens.isDark ? 0.30 : 0.18),
            tokens.gold.withValues(alpha: tokens.isDark ? 0.16 : 0.18),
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
                  AppLocalizations.translate(
                    languageCode,
                    'ramadan_day',
                    replacements: {'day': hijri.hDay.toString()},
                  ),
                  style: AppTextStyles.display(
                    context,
                    fontSize: 18,
                    color: tokens.ink,
                  ),
                ),
              ),
              if (isLastTen)
                Container(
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
                    style: AppTextStyles.caption(
                      context,
                      color: tokens.goldInk,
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
                  Row(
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
                      const SizedBox(width: 10),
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
          Text(
            label,
            style: AppTextStyles.caption(context, color: tokens.inkMuted),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: AppTextStyles.body(
              context,
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: tokens.ink,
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
