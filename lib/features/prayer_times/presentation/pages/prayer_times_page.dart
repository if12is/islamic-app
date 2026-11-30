import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../../../core/utils/arabic_numerals.dart';
import '../../../../core/services/hijri_service.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_icon_tile.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_section.dart';
import '../../../../core/widgets/shortcut_grid.dart';
import 'hijri_calendar_page.dart';
import 'monthly_timetable_page.dart';
import 'nearby_mosques_page.dart';
import 'prayer_settings_page.dart';
import 'qibla_page.dart';
import 'travel_mode_page.dart';
import '../../../../core/widgets/custom_loader.dart';
import '../../../../shared/providers/app_providers.dart';
import '../providers/prayer_times_providers.dart';
import '../widgets/city_change_banner.dart';
import '../widgets/location_picker_sheet.dart';
import '../widgets/prayer_day_hero.dart';
import '../widgets/prayer_log_card.dart';
import '../widgets/prayer_times_card.dart';

class PrayerTimesPage extends ConsumerStatefulWidget {
  const PrayerTimesPage({super.key});

  @override
  ConsumerState<PrayerTimesPage> createState() => _PrayerTimesPageState();
}

class _PrayerTimesPageState extends ConsumerState<PrayerTimesPage> {
  Timer? _timer;
  DateTime _currentTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _currentTime = DateTime.now();
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _localizeDigits(BuildContext context, String input) =>
      localizeDigits(context, input);

  /// "٢٠ جمادى الأولى ١٤٤٨" — today in the Hijri calendar.
  String _hijriLabel(BuildContext context) {
    final offset = ref.watch(prayerCalculationSettingsProvider).hijriOffsetDays;
    final hijri = HijriService.fromGregorian(_currentTime, offsetDays: offset);
    final name = context.tr('prayer_hijri_month_${hijri.hMonth}');
    return _localizeDigits(context, '${hijri.hDay} $name ${hijri.hYear}');
  }

  @override
  Widget build(BuildContext context) {
    final locationAsync = ref.watch(currentLocationCoordinatesProvider);
    final selectedMethod = ref.watch(prayerMethodProvider);

    const fallbackCoordinates = UserCoordinates(
      latitude: 31.0345728,
      longitude: 30.4676864,
    );

    final coordinates = locationAsync.maybeWhen(
      data: (value) => value,
      orElse: () => fallbackCoordinates,
    );

    final method = ref
        .watch(sharedPreferencesProvider)
        .maybeWhen(
          data:
              (prefs) =>
                  prefs.getInt(AppConstants.prayerMethodKey) ?? selectedMethod,
          orElse: () => selectedMethod,
        );

    final params = PrayerTimesParams(
      latitude: coordinates.latitude,
      longitude: coordinates.longitude,
      method: method,
    );

    final prayerTimesAsync = ref.watch(prayerTimesProvider(params));

    Future<void> refreshAll() async {
      ref.invalidate(currentLocationCoordinatesProvider);
      ref.invalidate(prayerTimesProvider(params));
    }

    return AppScaffold(
      title: 'prayer_times',
      showBack: Navigator.of(context).canPop(),
      body: prayerTimesAsync.when(
        loading: () => const Center(child: CustomLoader()),
        error:
            (_, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const AppIconTile(
                      Icons.wifi_off_rounded,
                      role: AppIconRole.feature,
                      tone: AppIconTone.neutral,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      context.tr('unable_load_prayer_times_connection'),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body(context, fontSize: 15),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppGlassButton(
                      label: context.tr('retry'),
                      icon: Icons.refresh_rounded,
                      style: AppButtonStyle.primary,
                      onPressed: () {
                        ref.invalidate(currentLocationCoordinatesProvider);
                        ref.invalidate(prayerTimesProvider(params));
                      },
                    ),
                  ],
                ),
              ),
            ),
        data: (entity) {
          final tokens = context.tokens;
          final day = PrayerDayState.at(
            PrayerSlot.fromEntities(entity.prayers),
            _currentTime,
          );

          // The place name, not two numbers nobody can read.
          final locationLabel = ref.watch(locationLabelProvider);
          final isManualLocation = ref.watch(locationIsManualProvider);
          final locationText = locationLabel.maybeWhen(
            data:
                (label) =>
                    label.isEmpty ? context.tr('location_unknown') : label,
            orElse: () => context.tr('location_resolving'),
          );

          return RefreshIndicator(
            color: tokens.brand,
            onRefresh: refreshAll,
            child: ListView(
              padding: AppScaffold.scrollPaddingOf(context),
              children: [
                // The same glass panel as the dashboard: the day's arc with the
                // countdown in its bowl and the five prayers beneath it. Here
                // its header names the place (a chip that opens the picker).
                PrayerDayPanel(
                  prayers: entity.prayers,
                  now: _currentTime,
                  header: PrayerHeroHeader(
                    dateLabel: _hijriLabel(context),
                    locationLabel: locationText,
                    locationIcon:
                        isManualLocation
                            ? Icons.push_pin_rounded
                            : Icons.my_location_rounded,
                    onLocationTap: () async {
                      await LocationPickerSheet.show(context);
                      ref.invalidate(prayerTimesProvider(params));
                    },
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // The five times, written out, before anything else asks for
                // attention. This tab is opened to read a time, and until now
                // it opened on a picture of one: the arc, the location card
                // and the log card all came first, so a reader had to scroll
                // before a single number appeared in words.
                SectionHeader(title: context.tr('prayer_times_today')),
                PrayerTimesCard(
                  rows: [
                    for (final slot in day.slots)
                      PrayerRowData(
                        id: slot.id,
                        name: PrayerSlot.displayName(context, slot.prayer.name),
                        time: PrayerSlot.clock(context, slot.time),
                        icon: PrayerSlot.iconFor(slot.prayer.name),
                        state:
                            day.current?.id == slot.id
                                ? PrayerRowState.current
                                : day.next?.id == slot.id
                                ? PrayerRowState.next
                                : day.pastIds.contains(slot.id)
                                ? PrayerRowState.past
                                : PrayerRowState.upcoming,
                      ),
                  ],
                ),

                const SizedBox(height: AppSpacing.lg),

                // The six tools, straight after the times rather than at the
                // foot of the page. They were about seventeen hundred pixels
                // down — two full screens — and two of them, the mosques
                // nearby and the travel mode, are wanted precisely when the
                // reader is somewhere unfamiliar and in a hurry.
                SectionHeader(title: context.tr('prayer_tools')),
                ShortcutGrid(
                  items: [
                    ShortcutItem(
                      icon: Icons.explore_outlined,
                      label: context.tr('qibla_direction'),
                      onTap:
                          () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const QiblaPage(),
                            ),
                          ),
                    ),
                    ShortcutItem(
                      icon: Icons.calendar_month_outlined,
                      label: context.tr('hijri_calendar'),
                      onTap:
                          () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const HijriCalendarPage(),
                            ),
                          ),
                    ),
                    ShortcutItem(
                      icon: Icons.tune,
                      label: context.tr('prayer_settings'),
                      onTap:
                          () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const PrayerSettingsPage(),
                            ),
                          ),
                    ),
                    ShortcutItem(
                      icon: Icons.calendar_view_month_outlined,
                      label: context.tr('monthly_timetable'),
                      onTap: () => MonthlyTimetablePage.open(context),
                    ),
                    ShortcutItem(
                      icon: Icons.mosque_outlined,
                      label: context.tr('nearby_mosques'),
                      onTap: () => NearbyMosquesPage.open(context),
                    ),
                    ShortcutItem(
                      icon: Icons.flight_takeoff_outlined,
                      label: context.tr('travel_mode'),
                      onTap: () => TravelModePage.open(context),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                const CityChangeBanner(),

                const PrayerLogCard(),
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          );
        },
      ),
    );
  }
}
