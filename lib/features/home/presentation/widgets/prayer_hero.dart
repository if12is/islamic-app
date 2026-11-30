import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../prayer_times/domain/entities/prayer_times_entity.dart';
import '../../../prayer_times/presentation/widgets/location_picker_sheet.dart';
import '../../../prayer_times/presentation/widgets/prayer_day_hero.dart';

export '../../../prayer_times/presentation/widgets/prayer_day_hero.dart'
    show
        PrayerArc,
        PrayerDayPanel,
        PrayerDayState,
        PrayerSlot,
        PrayerStrip,
        prayerHijriDateLabel;

/// The dashboard's name for a prayer of the day; the same class the prayer tab
/// uses.
typedef HomePrayerSlot = PrayerSlot;

/// The hero of the dashboard: exactly the prayer tab's panel — the Hijri date
/// and the place chip, the day's arc with the countdown in its bowl, and the
/// five prayers as a timeline. Only the timeline's tap differs: here it opens
/// the prayer tab.
///
/// It is the only part of the dashboard that moves every second, so it owns the
/// clock (inside [PrayerDayPanel]); the rest of the page does not rebuild with
/// it.
class PrayerHero extends ConsumerWidget {
  const PrayerHero({
    super.key,
    required this.prayers,
    required this.dateLabel,
    required this.onOpenPrayers,
    this.locationLabel,
    this.onLocationTap,
  });

  final List<PrayerEntity> prayers;

  /// The date line in the header ("٢٩ جمادى الأولى ١٤٤٨").
  final String dateLabel;

  /// The place shown on the chip; "location not set" when there is none.
  final String? locationLabel;

  /// Tapping the timeline opens the prayer tab.
  final VoidCallback onOpenPrayers;

  /// What the place chip does; by default it opens the location sheet.
  final VoidCallback? onLocationTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manual = ref.watch(locationIsManualProvider);
    final place = locationLabel;

    return PrayerDayPanel(
      prayers: prayers,
      header: PrayerHeroHeader(
        dateLabel: dateLabel,
        locationLabel:
            place == null || place.isEmpty
                ? context.tr('location_unknown')
                : place,
        locationIcon:
            manual ? Icons.push_pin_rounded : Icons.my_location_rounded,
        onLocationTap: onLocationTap ?? () => LocationPickerSheet.show(context),
      ),
      onTapStrip: onOpenPrayers,
    );
  }
}
