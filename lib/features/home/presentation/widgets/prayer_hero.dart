import 'package:flutter/material.dart';

import '../../../prayer_times/domain/entities/prayer_times_entity.dart';
import '../../../prayer_times/presentation/widgets/prayer_day_hero.dart';

export '../../../prayer_times/presentation/widgets/prayer_day_hero.dart'
    show PrayerArc, PrayerDayPanel, PrayerDayState, PrayerSlot, PrayerStrip;

/// The dashboard's name for a prayer of the day; the same class the prayer tab
/// uses.
typedef HomePrayerSlot = PrayerSlot;

/// The hero of the dashboard: the day's arc — how long until the next prayer,
/// and how much of the window since the last one has gone — and the five
/// prayers laid out beneath it as a timeline, in one glass panel.
///
/// It is the only part of the dashboard that moves every second, so it owns the
/// clock (inside [PrayerDayPanel]); the rest of the page does not rebuild with
/// it. The prayer tab draws the very same panel with a richer header.
class PrayerHero extends StatelessWidget {
  const PrayerHero({
    super.key,
    required this.prayers,
    required this.dateLabel,
    required this.onOpenPrayers,
    this.locationLabel,
  });

  final List<PrayerEntity> prayers;

  /// The date line in the header ("٢٩ جمادى الأولى ١٤٤٨").
  final String dateLabel;
  final String? locationLabel;

  /// Tapping the timeline opens the prayer tab.
  final VoidCallback onOpenPrayers;

  @override
  Widget build(BuildContext context) {
    return PrayerDayPanel(
      prayers: prayers,
      header: PrayerHeroHeader(
        dateLabel: dateLabel,
        locationLabel: locationLabel,
      ),
      onTapStrip: onOpenPrayers,
    );
  }
}
