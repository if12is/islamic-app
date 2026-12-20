import 'package:flutter/material.dart';

import '../theme/design_seasons.dart';
import '../theme/design_tokens.dart';
import 'hijri_service.dart';

/// Seasons the app dresses up for.
enum SeasonalEvent {
  none,

  /// 1-20 Ramadan, from the maghrib of 29/30 Sha'ban.
  ramadan,

  /// The last ten nights — the same month, dialled up. From the maghrib of the
  /// 20th, so the night of the 21st is already dressed.
  lastTenNights,

  /// Eid al-Fitr: the takbir night (from the maghrib of the last day of
  /// Ramadan) through 3 Shawwal.
  eidFitr,

  /// The first nine days of Dhul-Hijjah, with the Day of Arafah as a variant
  /// ([SeasonalPhase.isArafah]).
  dhulHijjah,

  /// Eid al-Adha and the days of Tashreeq, 10-13 Dhul-Hijjah.
  eidAdha,
}

/// Where inside a season the clock is: the numbers the banner and the cards
/// need, resolved once so they never disagree.
@immutable
class SeasonalPhase {
  const SeasonalPhase({
    this.hijriYear = 0,
    this.hijriMonth = 0,
    this.hijriDay = 0,
    this.afterMaghrib = false,
    this.isArafah = false,
    this.oddNight = false,
    this.tashreeqDay = false,
  });

  /// A phase for a season worn off-calendar (a pinned theme in July): no day
  /// counters, only the greeting.
  static const SeasonalPhase none = SeasonalPhase();

  final int hijriYear;
  final int hijriMonth;
  final int hijriDay;

  /// True from the maghrib on: the new Hijri day has already begun.
  final bool afterMaghrib;

  /// 9 Dhul-Hijjah (from the maghrib of the 8th).
  final bool isArafah;

  /// An odd night of the last ten (21, 23, 25, 27, 29).
  final bool oddNight;

  /// 11-13 Dhul-Hijjah.
  final bool tashreeqDay;

  bool get hasDate => hijriMonth != 0;

  @override
  bool operator ==(Object other) =>
      other is SeasonalPhase &&
      other.hijriYear == hijriYear &&
      other.hijriMonth == hijriMonth &&
      other.hijriDay == hijriDay &&
      other.afterMaghrib == afterMaghrib &&
      other.isArafah == isArafah &&
      other.oddNight == oddNight &&
      other.tashreeqDay == tashreeqDay;

  @override
  int get hashCode => Object.hash(
    hijriYear,
    hijriMonth,
    hijriDay,
    afterMaghrib,
    isArafah,
    oddNight,
    tashreeqDay,
  );
}

/// What the calendar says right now.
@immutable
class SeasonalResolution {
  const SeasonalResolution(this.event, this.phase);

  final SeasonalEvent event;
  final SeasonalPhase phase;

  @override
  bool operator ==(Object other) =>
      other is SeasonalResolution &&
      other.event == event &&
      other.phase == phase;

  @override
  int get hashCode => Object.hash(event, phase);
}

/// The Hijri calendar, read the way the Hijri calendar is read: a day begins at
/// sunset.
///
/// The date the seasons care about is the date *after* the maghrib of the
/// local prayer times — not Gregorian midnight — so the night of the 21st of
/// Ramadan, the takbir night of Eid and the eve of Arafah are all dressed on
/// the night they belong to. Without a location the maghrib falls back to
/// 18:00. The user's ±day adjustment applies on top, exactly as everywhere else
/// in the app.
class SeasonalResolver {
  SeasonalResolver._();

  /// Used when no prayer times are known yet.
  static const int fallbackMaghribHour = 18;

  /// The Gregorian day whose Hijri date applies at [now].
  static DateTime effectiveDay(DateTime now, {DateTime? maghrib}) {
    final cut =
        maghrib ?? DateTime(now.year, now.month, now.day, fallbackMaghribHour);
    final after = !now.isBefore(cut);
    return DateTime(now.year, now.month, now.day + (after ? 1 : 0));
  }

  static SeasonalResolution resolve({
    required DateTime now,
    DateTime? maghrib,
    int offsetDays = 0,
  }) {
    final cut =
        maghrib ?? DateTime(now.year, now.month, now.day, fallbackMaghribHour);
    final after = !now.isBefore(cut);
    final hijri = HijriService.fromGregorian(
      effectiveDay(now, maghrib: maghrib),
      offsetDays: offsetDays,
    );
    final month = hijri.hMonth;
    final day = hijri.hDay;

    SeasonalEvent event = SeasonalEvent.none;
    if (month == 9) {
      event = day >= 21 ? SeasonalEvent.lastTenNights : SeasonalEvent.ramadan;
    } else if (month == 10 && day <= 3) {
      event = SeasonalEvent.eidFitr;
    } else if (month == 12 && day <= 9) {
      event = SeasonalEvent.dhulHijjah;
    } else if (month == 12 && day >= 10 && day <= 13) {
      event = SeasonalEvent.eidAdha;
    }

    if (event == SeasonalEvent.none) {
      return const SeasonalResolution(SeasonalEvent.none, SeasonalPhase.none);
    }

    return SeasonalResolution(
      event,
      SeasonalPhase(
        hijriYear: hijri.hYear,
        hijriMonth: month,
        hijriDay: day,
        afterMaghrib: after,
        isArafah: HijriService.isArafah(month, day),
        oddNight: HijriService.isOddNightOfLastTen(month, day),
        tashreeqDay: HijriService.isTashreeq(month, day),
      ),
    );
  }
}

/// The next season on the calendar, for "Next: Ramadan in 12 days".
@immutable
class SeasonalUpcoming {
  const SeasonalUpcoming(this.event, this.days);

  final SeasonalEvent event;

  /// Whole days until the evening it begins.
  final int days;

  /// The first season after today's (or the next one, outside a season),
  /// found by walking the calendar forward evening by evening.
  static SeasonalUpcoming? after(DateTime now, {int offsetDays = 0}) {
    final base = DateTime(now.year, now.month, now.day);
    SeasonalEvent at(int i) =>
        SeasonalResolver.resolve(
          now: DateTime(base.year, base.month, base.day + i, 20),
          offsetDays: offsetDays,
        ).event;

    final today = at(0);
    for (var i = 1; i <= 420; i++) {
      final event = at(i);
      if (event != SeasonalEvent.none && event != today) {
        return SeasonalUpcoming(event, i);
      }
    }
    return null;
  }
}

/// Turns a season into a look.
///
/// A season is an atmosphere: it moves the accent *and* the ground, the
/// surfaces and the ink (night-indigo for Ramadan, brown-black for Adha, mint
/// for Fitr), and it adds painted ornament. The brand green stays exactly where
/// it was — it is the identity — and every screen picks all of this up for free
/// because the change happens in the tokens rather than in the screens.
class SeasonalTheme {
  SeasonalTheme._();

  /// The palette a season paints with, or null outside the seasons.
  static SeasonalPalette? paletteFor(SeasonalEvent event) {
    switch (event) {
      case SeasonalEvent.none:
        return null;
      case SeasonalEvent.ramadan:
        return SeasonalPalette.ramadan;
      case SeasonalEvent.lastTenNights:
        return SeasonalPalette.lastTen;
      case SeasonalEvent.eidFitr:
        return SeasonalPalette.eidFitr;
      case SeasonalEvent.dhulHijjah:
        return SeasonalPalette.dhulHijjah;
      case SeasonalEvent.eidAdha:
        return SeasonalPalette.eidAdha;
    }
  }

  /// The season for a Gregorian moment, from the calendar alone.
  static SeasonalEvent detect({
    DateTime? now,
    DateTime? maghrib,
    int hijriOffsetDays = 0,
  }) =>
      SeasonalResolver.resolve(
        now: now ?? DateTime.now(),
        maghrib: maghrib,
        offsetDays: hijriOffsetDays,
      ).event;

  /// Greeting shown on the banner.
  static String greetingKey(SeasonalEvent event, {bool arafah = false}) {
    switch (event) {
      case SeasonalEvent.ramadan:
        return 'season_ramadan_greeting';
      case SeasonalEvent.lastTenNights:
        return 'season_last_ten_greeting';
      case SeasonalEvent.eidFitr:
        return 'season_eid_fitr_greeting';
      case SeasonalEvent.dhulHijjah:
        return arafah
            ? 'season_arafah_greeting'
            : 'season_dhul_hijjah_greeting';
      case SeasonalEvent.eidAdha:
        return 'season_eid_adha_greeting';
      case SeasonalEvent.none:
        return '';
    }
  }

  static String subtitleKey(SeasonalEvent event, {bool arafah = false}) {
    switch (event) {
      case SeasonalEvent.ramadan:
        return 'season_ramadan_subtitle';
      case SeasonalEvent.lastTenNights:
        return 'season_last_ten_subtitle';
      case SeasonalEvent.eidFitr:
        return 'season_eid_fitr_subtitle';
      case SeasonalEvent.dhulHijjah:
        return arafah
            ? 'season_arafah_subtitle'
            : 'season_dhul_hijjah_subtitle';
      case SeasonalEvent.eidAdha:
        return 'season_eid_adha_subtitle';
      case SeasonalEvent.none:
        return '';
    }
  }

  /// A short name for pickers and chips.
  static String nameKey(SeasonalEvent event) {
    switch (event) {
      case SeasonalEvent.ramadan:
        return 'season_name_ramadan';
      case SeasonalEvent.lastTenNights:
        return 'season_name_last_ten';
      case SeasonalEvent.eidFitr:
        return 'season_name_eid_fitr';
      case SeasonalEvent.dhulHijjah:
        return 'season_name_dhul_hijjah';
      case SeasonalEvent.eidAdha:
        return 'season_name_eid_adha';
      case SeasonalEvent.none:
        return 'season_name_none';
    }
  }

  /// Dress a token set for the season.
  ///
  /// Overrides the ground, surfaces, ink, accent and wash for the season and
  /// mode; never the brand, never `danger`, never the glass edge.
  static AppTokens dress(AppTokens base, SeasonalEvent event) {
    final palette = paletteFor(event);
    if (palette == null) {
      return base;
    }
    final p = palette.of(dark: base.isDark);

    return base.copyWith(
      ground: p.ground,
      groundAlt: p.groundAlt,
      surface: p.surface,
      surfaceRaised: p.surfaceRaised,
      ink: p.ink,
      inkMuted: p.inkMuted,
      inkFaint: p.inkFaint,
      line: p.line,
      brandSoft: p.brandSoft,
      gold: p.gold,
      goldBright: p.goldBright,
      goldInk: p.goldInk,
      onGold: p.onGold,
      glassTint: p.surface.withValues(alpha: base.glassTint.a),
      heroGradient: p.heroGradient,
      meshTop: p.meshTop,
      meshBottom: p.meshBottom,
    );
  }
}
