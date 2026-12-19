import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/services/location_service.dart';
import 'package:islamic_app/core/services/seasonal_settings.dart';
import 'package:islamic_app/core/services/seasonal_theme.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/core/widgets/seasonal_banner.dart';
import 'package:islamic_app/core/widgets/seasonal_decor.dart';
import 'package:islamic_app/features/home/presentation/widgets/seasonal_cards.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Every season's banner and cards, on a cramped phone with large text and on
/// an ordinary one, in both languages, themes and directions. One overflow
/// stripe fails the test.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeThemeProvider();
  });

  SeasonalPhase phase(int month, int day, {bool afterMaghrib = false}) =>
      SeasonalPhase(
        hijriYear: 1448,
        hijriMonth: month,
        hijriDay: day,
        afterMaghrib: afterMaghrib,
        isArafah: month == 12 && day == 9,
        oddNight: month == 9 && day >= 21 && day.isOdd,
        tashreeqDay: month == 12 && day >= 11 && day <= 13,
      );

  final seasons = <String, (SeasonalEvent, SeasonalPhase)>{
    'ramadan 12': (SeasonalEvent.ramadan, phase(9, 12)),
    'last ten, 27': (SeasonalEvent.lastTenNights, phase(9, 27)),
    'last ten, 24': (SeasonalEvent.lastTenNights, phase(9, 24)),
    'fitr': (SeasonalEvent.eidFitr, phase(10, 1)),
    'dhul-hijjah 4': (SeasonalEvent.dhulHijjah, phase(12, 4)),
    'arafah': (SeasonalEvent.dhulHijjah, phase(12, 9)),
    'adha 11': (SeasonalEvent.eidAdha, phase(12, 11)),
  };

  Widget host(
    SeasonalEvent event,
    SeasonalPhase phase, {
    required bool arabic,
    required bool dark,
    bool offSeason = false,
    Set<SeasonalChip> chips = const {},
  }) {
    final light = SeasonalTheme.dress(AppTokens.light, event);
    final night = SeasonalTheme.dress(AppTokens.dark, event);
    final state = SeasonalState(
      event: event,
      phase: offSeason ? SeasonalPhase.none : phase,
      calendarEvent: offSeason ? SeasonalEvent.none : event,
      mode: offSeason ? SeasonalMode.pinned : SeasonalMode.auto,
      offSeason: offSeason,
    );
    final moment = DateTime(2027, 2, 20, 21);
    return ProviderScope(
      overrides: [
        seasonalStateProvider.overrideWithValue(state),
        seasonalMomentProvider.overrideWithValue(moment),
        seasonalHijriDateProvider.overrideWithValue((
          year: 1448,
          month: phase.hijriMonth,
          day: phase.hijriDay,
        )),
        seasonalDayTimesProvider.overrideWithValue(
          SeasonalDayTimes(
            fajr: DateTime(2027, 2, 20, 5, 10),
            sunrise: DateTime(2027, 2, 20, 6, 30),
            maghrib: DateTime(2027, 2, 20, 17, 45),
            nextFajr: DateTime(2027, 2, 21, 5, 9),
            previousMaghrib: DateTime(2027, 2, 19, 17, 44),
          ),
        ),
        currentLocationCoordinatesProvider.overrideWith(
          (ref) async => const UserCoordinates(
            latitude: 30.04,
            longitude: 31.23,
            source: LocationSource.manual,
          ),
        ),
        seasonalSettingsProvider.overrideWith(
          () => _FixedSettings(SeasonalSettings(chips: chips, udhiyah: true)),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.from(light),
        darkTheme: AppTheme.from(night),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        locale: Locale(arabic ? 'ar' : 'en'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder:
            (context, child) => AppGlassScope(
              lightTokens: light,
              darkTokens: night,
              child: SeasonalDecorScope(state: state, child: child!),
            ),
        home: Scaffold(
          body: SeasonalDecor(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                SeasonalBanner(
                  event: event,
                  phase: state.phase,
                  offSeason: offSeason,
                ),
                const SizedBox(height: 16),
                const SeasonalCardsSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  for (final entry in seasons.entries) {
    for (final width in [320.0, 390.0]) {
      for (final (arabic, dark) in [
        (true, false),
        (true, true),
        (false, false),
        (false, true),
      ]) {
        testWidgets(
          '${entry.key} · ${width.toInt()}px · ${arabic ? 'ar' : 'en'} · '
          '${dark ? 'dark' : 'light'} · 1.3× text',
          (tester) async {
            tester.view.physicalSize = Size(width, 900);
            tester.view.devicePixelRatio = 1;
            tester.platformDispatcher.textScaleFactorTestValue = 1.3;
            addTearDown(tester.view.reset);
            addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

            await tester.pumpWidget(
              host(
                entry.value.$1,
                entry.value.$2,
                arabic: arabic,
                dark: dark,
                chips: SeasonalChip.values.toSet(),
              ),
            );
            for (var i = 0; i < 3; i++) {
              await tester.pump(const Duration(milliseconds: 250));
            }
            expect(tester.takeException(), isNull);
            expect(find.byType(SeasonalBanner), findsOneWidget);
          },
        );
      }
    }
  }

  testWidgets('a pinned theme off its own days shows no day counters', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      host(
        SeasonalEvent.lastTenNights,
        phase(9, 27),
        arabic: true,
        dark: false,
        offSeason: true,
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    // No "27 Ramadan" pill and no odd-night card, only the greeting.
    expect(find.text('ليلة وترية'), findsNothing);
    expect(find.text('الليالي الوترية'), findsNothing);
    expect(find.text('العشر الأواخر'), findsWidgets);
  });

  testWidgets('the odd-night card shows both halves of the wording', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      host(SeasonalEvent.lastTenNights, phase(9, 27), arabic: true, dark: false),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('الليالي الوترية'), findsOneWidget);
    expect(find.textContaining('تحرّوا ليلة القدر في الليالي الوترية'),
        findsWidgets);
    expect(find.textContaining('والأرجح ليلة ٢٧'), findsWidgets);
    expect(find.textContaining('وَلَا يُجْزَمُ بِذَلِكَ'), findsOneWidget);
  });
}

class _FixedSettings extends SeasonalSettingsNotifier {
  _FixedSettings(this._value);

  final SeasonalSettings _value;

  @override
  SeasonalSettings build() => _value;
}
