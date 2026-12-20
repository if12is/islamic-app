import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/services/hijri_service.dart';
import 'package:islamic_app/core/services/seasonal_settings.dart';
import 'package:islamic_app/core/services/seasonal_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Gregorian day a Hijri date of 1448 falls on, on the plain calendar.
DateTime day(int month, int d, {int offset = 0}) =>
    HijriService.toGregorian(1448, month, d, offsetDays: offset);

DateTime at(DateTime date, int hour, [int minute = 0]) =>
    DateTime(date.year, date.month, date.day, hour, minute);

SeasonalResolution resolve(
  DateTime now, {
  DateTime? maghrib,
  int offset = 0,
}) => SeasonalResolver.resolve(now: now, maghrib: maghrib, offsetDays: offset);

void main() {
  group('Season windows follow the Hijri calendar', () {
    test('Ramadan is 1-20, then the last ten nights', () {
      expect(resolve(at(day(9, 1), 12)).event, SeasonalEvent.ramadan);
      expect(resolve(at(day(9, 20), 12)).event, SeasonalEvent.ramadan);
      expect(resolve(at(day(9, 21), 12)).event, SeasonalEvent.lastTenNights);
      expect(resolve(at(day(9, 29), 12)).event, SeasonalEvent.lastTenNights);
    });

    test('Eid al-Fitr is 1-3 Shawwal only', () {
      expect(resolve(at(day(10, 1), 12)).event, SeasonalEvent.eidFitr);
      expect(resolve(at(day(10, 3), 12)).event, SeasonalEvent.eidFitr);
      expect(resolve(at(day(10, 4), 12)).event, SeasonalEvent.none);
    });

    test('the first nine of Dhul-Hijjah, with Arafah on the 9th', () {
      expect(resolve(at(day(12, 1), 12)).event, SeasonalEvent.dhulHijjah);
      final eight = resolve(at(day(12, 8), 12));
      expect(eight.event, SeasonalEvent.dhulHijjah);
      expect(eight.phase.isArafah, isFalse);
      final nine = resolve(at(day(12, 9), 12));
      expect(nine.event, SeasonalEvent.dhulHijjah);
      expect(nine.phase.isArafah, isTrue);
    });

    test('Eid al-Adha and Tashreeq are 10-13 Dhul-Hijjah', () {
      expect(resolve(at(day(12, 10), 12)).event, SeasonalEvent.eidAdha);
      final thirteen = resolve(at(day(12, 13), 12));
      expect(thirteen.event, SeasonalEvent.eidAdha);
      expect(thirteen.phase.tashreeqDay, isTrue);
      expect(resolve(at(day(12, 13), 20)).event, SeasonalEvent.none);
    });

    test('an ordinary day is no season at all', () {
      expect(resolve(at(day(2, 12), 12)).event, SeasonalEvent.none);
      expect(resolve(at(day(8, 15), 12)).event, SeasonalEvent.none);
      expect(resolve(at(day(3, 12), 12)).event, SeasonalEvent.none); // Mawlid
      expect(resolve(at(day(7, 27), 12)).event, SeasonalEvent.none); // Isra'
    });
  });

  group('The day turns over at the maghrib, not at midnight', () {
    test('the night of the 21st is already the last ten', () {
      final twenty = day(9, 20);
      expect(resolve(at(twenty, 17, 59)).event, SeasonalEvent.ramadan);
      final evening = resolve(at(twenty, 18, 1));
      expect(evening.event, SeasonalEvent.lastTenNights);
      expect(evening.phase.hijriDay, 21);
      expect(evening.phase.oddNight, isTrue);
      expect(evening.phase.afterMaghrib, isTrue);
    });

    test('the real maghrib is used when it is known', () {
      final twenty = day(9, 20);
      final maghrib = at(twenty, 16, 40);
      expect(
        resolve(at(twenty, 16, 30), maghrib: maghrib).event,
        SeasonalEvent.ramadan,
      );
      expect(
        resolve(at(twenty, 16, 45), maghrib: maghrib).event,
        SeasonalEvent.lastTenNights,
      );
      // With no maghrib it would still be 18:00 — the known one wins.
      expect(resolve(at(twenty, 16, 45)).event, SeasonalEvent.ramadan);
    });

    test('the takbir night begins at the maghrib of the last Ramadan day', () {
      final last = day(9, HijriService.daysInMonth(1448, 9));
      expect(resolve(at(last, 12)).event, SeasonalEvent.lastTenNights);
      final night = resolve(at(last, 19));
      expect(night.event, SeasonalEvent.eidFitr);
      expect(night.phase.hijriDay, 1);
    });

    test('Eid ends at the maghrib of 3 Shawwal', () {
      final three = day(10, 3);
      expect(resolve(at(three, 17)).event, SeasonalEvent.eidFitr);
      expect(resolve(at(three, 19)).event, SeasonalEvent.none);
    });

    test('Arafah starts on the eve; Eid al-Adha on the night of the 9th', () {
      final eight = day(12, 8);
      expect(resolve(at(eight, 17)).phase.isArafah, isFalse);
      expect(resolve(at(eight, 19)).phase.isArafah, isTrue);
      final nine = day(12, 9);
      expect(resolve(at(nine, 19)).event, SeasonalEvent.eidAdha);
    });

    test('Dhul-Hijjah begins at the maghrib of the last of Dhul-Qa‘dah', () {
      final last = day(11, HijriService.daysInMonth(1448, 11));
      expect(resolve(at(last, 12)).event, SeasonalEvent.none);
      expect(resolve(at(last, 19)).event, SeasonalEvent.dhulHijjah);
    });
  });

  group('The Hijri offset moves the seasons like it moves the calendar', () {
    test('+1 brings Ramadan a day earlier on the Gregorian calendar', () {
      final firstOfRamadan = day(9, 1); // on the plain calendar
      expect(
        resolve(at(firstOfRamadan, 12)).event,
        SeasonalEvent.ramadan,
        reason: 'plain calendar',
      );
      final eveOfRamadan = DateTime(
        firstOfRamadan.year,
        firstOfRamadan.month,
        firstOfRamadan.day - 1,
      );
      expect(resolve(at(eveOfRamadan, 12)).event, SeasonalEvent.none);
      expect(
        resolve(at(eveOfRamadan, 12), offset: 1).event,
        SeasonalEvent.ramadan,
        reason: 'the country announced one day earlier',
      );
    });

    test('-1 holds the season a day longer', () {
      final afterEid = day(10, 4);
      expect(resolve(at(afterEid, 12)).event, SeasonalEvent.none);
      expect(resolve(at(afterEid, 12), offset: -1).event, SeasonalEvent.eidFitr);
    });
  });

  group('The next season', () {
    test('counts the days to Ramadan from the middle of Sha‘ban', () {
      final now = at(day(8, 15), 12);
      final next = SeasonalUpcoming.after(now);
      expect(next, isNotNull);
      expect(next!.event, SeasonalEvent.ramadan);
      expect(next.days, inInclusiveRange(13, 16));
    });
  });

  group('Precedence: off > guest visit > pinned > automatic', () {
    final calendarEid = SeasonalResolution(
      SeasonalEvent.eidFitr,
      const SeasonalPhase(hijriYear: 1448, hijriMonth: 10, hijriDay: 1),
    );
    final calendarNone = SeasonalResolution(
      SeasonalEvent.none,
      SeasonalPhase.none,
    );

    SeasonalState state(SeasonalSettings s, SeasonalResolution c) =>
        SeasonalSettingsStore.resolve(s, c);

    test('automatic follows the calendar', () {
      final s = state(const SeasonalSettings(), calendarEid);
      expect(s.event, SeasonalEvent.eidFitr);
      expect(s.offSeason, isFalse);
      expect(s.counters, isTrue);
      expect(state(const SeasonalSettings(), calendarNone).active, isFalse);
    });

    test('off wins over everything, even a guest visit', () {
      final s = state(
        const SeasonalSettings(
          mode: SeasonalMode.off,
          pinned: SeasonalEvent.ramadan,
          guest: SeasonalEvent.eidFitr,
        ),
        calendarEid,
      );
      expect(s.event, SeasonalEvent.none);
      expect(s.calendarEvent, SeasonalEvent.eidFitr);
    });

    test('pinned wears its theme all year, with no day counters', () {
      final s = state(
        const SeasonalSettings(
          mode: SeasonalMode.pinned,
          pinned: SeasonalEvent.ramadan,
        ),
        calendarNone,
      );
      expect(s.event, SeasonalEvent.ramadan);
      expect(s.offSeason, isTrue);
      expect(s.counters, isFalse);
      expect(s.phase, SeasonalPhase.none);
      expect(s.pinnedByUser, isTrue);
    });

    test('a guest visit wears the real season while it lasts', () {
      const settings = SeasonalSettings(
        mode: SeasonalMode.pinned,
        pinned: SeasonalEvent.ramadan,
        guest: SeasonalEvent.eidFitr,
      );
      final during = state(settings, calendarEid);
      expect(during.event, SeasonalEvent.eidFitr);
      expect(during.offSeason, isFalse);
      expect(during.phase.hijriDay, 1);

      // The season ends: the pinned theme comes back by itself.
      final after = state(settings, calendarNone);
      expect(after.event, SeasonalEvent.ramadan);
      expect(after.offSeason, isTrue);
    });

    test('a pinned user is asked once per season, never silently switched', () {
      const pinned = SeasonalSettings(
        mode: SeasonalMode.pinned,
        pinned: SeasonalEvent.ramadan,
      );
      expect(state(pinned, calendarEid).event, SeasonalEvent.ramadan);
      expect(SeasonalSettingsStore.promptDue(pinned, calendarEid), isTrue);

      final answered = pinned.copyWith(
        promptHandledFor: SeasonalSettingsStore.promptKeyFor(calendarEid),
      );
      expect(SeasonalSettingsStore.promptDue(answered, calendarEid), isFalse);

      final never = pinned.copyWith(neverAsk: true);
      expect(SeasonalSettingsStore.promptDue(never, calendarEid), isFalse);
    });

    test('automatic and off users are never asked, nor is a matching pin', () {
      expect(
        SeasonalSettingsStore.promptDue(const SeasonalSettings(), calendarEid),
        isFalse,
      );
      expect(
        SeasonalSettingsStore.promptDue(
          const SeasonalSettings(mode: SeasonalMode.off),
          calendarEid,
        ),
        isFalse,
      );
      expect(
        SeasonalSettingsStore.promptDue(
          const SeasonalSettings(
            mode: SeasonalMode.pinned,
            pinned: SeasonalEvent.eidFitr,
          ),
          calendarEid,
        ),
        isFalse,
      );
      expect(
        SeasonalSettingsStore.promptDue(
          const SeasonalSettings(
            mode: SeasonalMode.pinned,
            pinned: SeasonalEvent.ramadan,
          ),
          calendarNone,
        ),
        isFalse,
      );
    });
  });

  group('Stored settings', () {
    test('default to automatic with every optional card off', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = SeasonalSettingsStore.read(
        await SharedPreferences.getInstance(),
      );
      expect(settings.mode, SeasonalMode.auto);
      expect(settings.animate, isTrue);
      expect(settings.chips, isEmpty);
      expect(settings.udhiyah, isFalse);
    });

    test('the old preview pref migrates to a pinned theme', () async {
      SharedPreferences.setMockInitialValues({
        'seasonal_preview_event': 'eidAdha',
      });
      final prefs = await SharedPreferences.getInstance();

      final read = SeasonalSettingsStore.read(prefs);
      expect(read.mode, SeasonalMode.pinned);
      expect(read.pinned, SeasonalEvent.eidAdha);

      await SeasonalSettingsStore.migrate(prefs);
      expect(prefs.containsKey('seasonal_preview_event'), isFalse);
      expect(prefs.getString(SeasonalSettingsStore.modeKey), 'pinned');
      expect(prefs.getString(SeasonalSettingsStore.pinnedKey), 'eidAdha');
      final again = SeasonalSettingsStore.read(prefs);
      expect(again.mode, SeasonalMode.pinned);
      expect(again.pinned, SeasonalEvent.eidAdha);
    });

    test('a junk or missing legacy value stays automatic', () async {
      SharedPreferences.setMockInitialValues({
        'seasonal_preview_event': 'none',
      });
      final prefs = await SharedPreferences.getInstance();
      expect(SeasonalSettingsStore.read(prefs).mode, SeasonalMode.auto);
    });

    test('a saved choice beats the legacy pref', () async {
      SharedPreferences.setMockInitialValues({
        'seasonal_preview_event': 'eidAdha',
        'seasonal_mode': 'auto',
      });
      final prefs = await SharedPreferences.getInstance();
      expect(SeasonalSettingsStore.read(prefs).mode, SeasonalMode.auto);
    });

    test('everything round-trips', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      const settings = SeasonalSettings(
        mode: SeasonalMode.pinned,
        pinned: SeasonalEvent.dhulHijjah,
        guest: SeasonalEvent.eidAdha,
        promptHandledFor: 'eidAdha:1448',
        neverAsk: true,
        animate: false,
        intensity: SeasonalIntensity.quiet,
        chips: {SeasonalChip.friday, SeasonalChip.whiteDays},
        udhiyah: true,
      );
      await SeasonalSettingsStore.write(prefs, settings);
      expect(SeasonalSettingsStore.read(prefs), settings);
    });
  });
}
