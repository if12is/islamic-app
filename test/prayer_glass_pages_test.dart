import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/core/widgets/app_section.dart';
import 'package:islamic_app/features/prayer_times/data/services/mosque_finder.dart';
import 'package:islamic_app/features/prayer_times/domain/nearby_mosque.dart';
import 'package:islamic_app/features/prayer_times/presentation/pages/hijri_calendar_page.dart';
import 'package:islamic_app/features/prayer_times/presentation/pages/monthly_timetable_page.dart';
import 'package:islamic_app/features/prayer_times/presentation/pages/nearby_mosques_page.dart';
import 'package:islamic_app/features/prayer_times/presentation/pages/prayer_settings_page.dart';
import 'package:islamic_app/features/prayer_times/presentation/pages/qibla_page.dart';
import 'package:islamic_app/features/prayer_times/presentation/pages/travel_mode_page.dart';
import 'package:islamic_app/features/prayer_times/presentation/providers/nearby_mosques_provider.dart';
import 'package:islamic_app/features/prayer_times/presentation/widgets/mosque_radar.dart';
import 'package:islamic_app/features/prayer_times/presentation/widgets/prayer_log_card.dart';
import 'package:islamic_app/features/prayer_times/data/prayer_log_store.dart';
import 'package:islamic_app/features/prayer_times/domain/entities/prayer_times_entity.dart';
import 'package:islamic_app/features/prayer_times/presentation/widgets/prayer_day_hero.dart';
import 'package:islamic_app/features/prayer_times/presentation/widgets/prayer_times_card.dart';
import 'package:islamic_app/features/prayer_times/presentation/widgets/qibla_compass.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeMosques extends NearbyMosquesController {
  @override
  NearbyMosquesState build() {
    NearbyMosque m(
      int i,
      String ar,
      double d,
      double b, {
      bool musalla = false,
    }) => NearbyMosque(
      osmType: 'node',
      osmId: i,
      latitude: 31.03,
      longitude: 30.46,
      distanceMetres: d,
      bearing: b,
      nameAr: ar,
      isMusalla: musalla,
    );
    return NearbyMosquesState(
      radiusMetres: 2000,
      result: MosqueSearchResult(
        mosques: [
          m(1, 'مسجد الرحمن', 140, 20),
          m(2, 'مسجد التوحيد', 380, 110),
          m(3, '', 620, 200),
          m(4, 'مصلى المول', 910, 280, musalla: true),
        ],
        latitude: 31.03,
        longitude: 30.46,
        radiusMetres: 2000,
        fetchedAt: DateTime(2026, 1, 1),
      ),
    );
  }

  @override
  Future<void> load({bool refresh = false}) async {}
}

/// The prayer pages, mounted the way the app mounts them, at the sizes,
/// directions, themes and text scales the app really runs in.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeThemeProvider();
  });

  Widget app(
    Widget home, {
    bool dark = false,
    bool rtl = true,
    double textScale = 1.0,
  }) {
    final light = AppTokens.light;
    final night = AppTokens.dark;
    return ProviderScope(
      overrides: [
        currentLocationCoordinatesProvider.overrideWith(
          (ref) async => const UserCoordinates(
            latitude: 31.0345728,
            longitude: 30.4676864,
          ),
        ),
        nearbyMosquesProvider.overrideWith(_FakeMosques.new),
      ],
      child: MaterialApp(
        theme: AppTheme.from(light),
        darkTheme: AppTheme.from(night),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        locale: Locale(rtl ? 'ar' : 'en'),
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
              child: MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(textScale)),
                child: child!,
              ),
            ),
        home: home,
      ),
    );
  }

  void viewport(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 1200));
  }

  const sizes = [Size(320, 640), Size(390, 844), Size(768, 1024)];

  group('PrayerDayPanel', () {
    const prayers = [
      PrayerEntity(name: 'Fajr', time: '05:00'),
      PrayerEntity(name: 'Dhuhr', time: '12:30'),
      PrayerEntity(name: 'Asr', time: '15:45'),
      PrayerEntity(name: 'Maghrib', time: '18:20'),
      PrayerEntity(name: 'Isha', time: '19:40'),
    ];

    DateTime at(int hour, [int minute = 0]) {
      final n = DateTime.now();
      return DateTime(n.year, n.month, n.day, hour, minute);
    }

    Widget panel(
      DateTime now, {
      VoidCallback? onPlace,
      VoidCallback? onStrip,
    }) => Scaffold(
      body: SingleChildScrollView(
        child: PrayerDayPanel(
          prayers: prayers,
          now: now,
          onTapStrip: onStrip,
          header: PrayerHeroHeader(
            dateLabel: '٢٠ جمادى الآخرة ١٤٤٨',
            locationLabel: 'دمنهور، البحيرة، مصر',
            onLocationTap: onPlace ?? () {},
          ),
        ),
      ),
    );

    testWidgets('lays out at every size, theme, direction and text scale', (
      tester,
    ) async {
      for (final size in sizes) {
        for (final dark in [false, true]) {
          for (final rtl in [true, false]) {
            for (final scale in [1.0, 1.3]) {
              viewport(tester, size);
              await tester.pumpWidget(
                app(
                  panel(at(14), onPlace: () {}),
                  dark: dark,
                  rtl: rtl,
                  textScale: scale,
                ),
              );
              await settle(tester);
              expect(
                tester.takeException(),
                isNull,
                reason: '$size dark=$dark rtl=$rtl scale=$scale',
              );
            }
          }
        }
      }
    });

    testWidgets('names the next prayer and counts down to it', (tester) async {
      viewport(tester, const Size(390, 844));
      await tester.pumpWidget(app(panel(at(14))));
      await settle(tester);

      expect(find.textContaining('حتى العصر'), findsOneWidget);
      // 14:00 to 15:45 is an hour and forty-five minutes.
      expect(find.text('٤٥'), findsOneWidget);
      // All five prayers are on the timeline.
      for (final name in ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء']) {
        expect(find.text(name), findsWidgets);
      }
    });

    testWidgets('after Isha it counts to tomorrow, not to zero', (
      tester,
    ) async {
      viewport(tester, const Size(390, 844));
      await tester.pumpWidget(app(panel(at(22))));
      await settle(tester);

      expect(find.textContaining('حتى الفجر'), findsOneWidget);
      expect(find.text('حان الآن'), findsNothing);
    });

    testWidgets('the place chip is a 44px target and opens the picker', (
      tester,
    ) async {
      viewport(tester, const Size(390, 844));
      var taps = 0;
      await tester.pumpWidget(app(panel(at(14), onPlace: () => taps++)));
      await settle(tester);

      final chip = find.ancestor(
        of: find.text('دمنهور، البحيرة، مصر'),
        matching: find.byType(InkWell),
      );
      expect(tester.getSize(chip.first).height, greaterThanOrEqualTo(44));
      await tester.tap(find.text('دمنهور، البحيرة، مصر'));
      expect(taps, 1);
    });

    test('PrayerDayState knows what has passed', () {
      final slots = PrayerSlot.fromEntities(prayers);

      final afternoon = PrayerDayState.at(slots, at(14));
      expect(afternoon.current?.id, 'dhuhr');
      expect(afternoon.next?.id, 'asr');
      expect(afternoon.pastIds, {'fajr'});
      expect(afternoon.progress, inInclusiveRange(0.0, 1.0));

      // Before Fajr the prayer just gone is last night's Isha, and nothing
      // of today has passed yet.
      final small = PrayerDayState.at(slots, at(3));
      expect(small.current?.id, 'isha');
      expect(small.next?.id, 'fajr');
      expect(small.pastIds, isEmpty);
      expect(small.untilNext(at(3)), const Duration(hours: 2));

      // After Isha the next Fajr is tomorrow's.
      final night = PrayerDayState.at(slots, at(22));
      expect(night.current?.id, 'isha');
      expect(night.next?.id, 'fajr');
      expect(night.untilNext(at(22)), const Duration(hours: 7));
      expect(night.pastIds, {'fajr', 'dhuhr', 'asr', 'maghrib'});
    });
  });

  group('PrayerTimesCard', () {
    testWidgets('marks the current and next prayer and ticks the past', (
      tester,
    ) async {
      viewport(tester, const Size(390, 844));
      await tester.pumpWidget(
        app(
          const Scaffold(
            body: SingleChildScrollView(
              child: PrayerTimesCard(
                rows: [
                  PrayerRowData(
                    id: 'fajr',
                    name: 'الفجر',
                    time: '٣:١٢ ص',
                    icon: Icons.wb_twilight_rounded,
                    state: PrayerRowState.past,
                  ),
                  PrayerRowData(
                    id: 'dhuhr',
                    name: 'الظهر',
                    time: '٩:٤٨ ص',
                    icon: Icons.light_mode_rounded,
                    state: PrayerRowState.current,
                  ),
                  PrayerRowData(
                    id: 'asr',
                    name: 'العصر',
                    time: '١٢:٣٦ م',
                    icon: Icons.wb_cloudy_outlined,
                    state: PrayerRowState.next,
                  ),
                  PrayerRowData(
                    id: 'maghrib',
                    name: 'المغرب',
                    time: '٢:٥٦ م',
                    icon: Icons.nights_stay_outlined,
                    state: PrayerRowState.upcoming,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await settle(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('الحالية'), findsOneWidget);
      expect(find.text('التالية'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    });
  });

  group('QiblaCompass', () {
    Future<StreamController<double>> mount(
      WidgetTester tester, {
      bool rtl = true,
      bool dark = false,
      double bearing = 137,
      Size size = const Size(390, 844),
    }) async {
      final headings = StreamController<double>.broadcast();
      addTearDown(headings.close);
      viewport(tester, size);
      await tester.pumpWidget(
        app(
          Scaffold(
            body: SingleChildScrollView(
              child: Center(
                child: QiblaCompass(
                  qiblaBearing: bearing,
                  alignedText: 'أنت في اتجاه القبلة',
                  headingStream: headings.stream,
                ),
              ),
            ),
          ),
          rtl: rtl,
          dark: dark,
        ),
      );
      await settle(tester);
      return headings;
    }

    testWidgets('tells you which way to turn, then that you are on it', (
      tester,
    ) async {
      final headings = await mount(tester);

      // Smoothing blends each reading in, so feed the same heading until the
      // dial has settled on it.
      for (var i = 0; i < 40; i++) {
        headings.add(20);
        await tester.pump(const Duration(milliseconds: 30));
      }
      await settle(tester);
      expect(find.textContaining('أدر الهاتف'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsNothing);

      for (var i = 0; i < 80; i++) {
        headings.add(137);
        await tester.pump(const Duration(milliseconds: 30));
      }
      await settle(tester);
      expect(find.text('أنت في اتجاه القبلة'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('crossing north takes the short way round', (tester) async {
      final headings = await mount(tester, bearing: 350);
      for (var i = 0; i < 60; i++) {
        headings.add(10);
        await tester.pump(const Duration(milliseconds: 30));
      }
      await settle(tester);
      // 350 -> 10 is 20 degrees, not 340.
      expect(find.textContaining('٢٠'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('lays out at every size, theme and direction', (tester) async {
      for (final size in sizes) {
        for (final dark in [false, true]) {
          for (final rtl in [true, false]) {
            final headings = await mount(
              tester,
              size: size,
              dark: dark,
              rtl: rtl,
            );
            headings.add(80);
            await settle(tester);
            expect(
              tester.takeException(),
              isNull,
              reason: '$size dark=$dark rtl=$rtl',
            );
          }
        }
      }
    });

    testWidgets('without a heading source it still builds and says something', (
      tester,
    ) async {
      viewport(tester, const Size(390, 844));
      await tester.pumpWidget(
        app(
          const Scaffold(
            body: SingleChildScrollView(
              child: QiblaCompass(
                qiblaBearing: 137,
                alignedText: 'أنت في اتجاه القبلة',
              ),
            ),
          ),
        ),
      );
      await settle(tester);
      // Whatever the platform's compass does, the screen still builds and
      // still has a sentence for the reader.
      expect(find.byType(HintPill), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Pages', () {
    for (final entry
        in <String, Widget Function()>{
          'qibla': () => const QiblaPage(),
          'hijri calendar': () => const HijriCalendarPage(),
          'monthly timetable': () => const MonthlyTimetablePage(),
          'nearby mosques': () => const NearbyMosquesPage(),
          'prayer settings': () => const PrayerSettingsPage(),
          'travel mode': () => const TravelModePage(),
        }.entries) {
      testWidgets('${entry.key} lays out in every direction and theme', (
        tester,
      ) async {
        for (final size in [const Size(320, 640), const Size(390, 844)]) {
          for (final dark in [false, true]) {
            for (final rtl in [true, false]) {
              viewport(tester, size);
              await tester.pumpWidget(
                app(entry.value(), dark: dark, rtl: rtl, textScale: 1.3),
              );
              await settle(tester);
              expect(
                tester.takeException(),
                isNull,
                reason: '${entry.key} $size dark=$dark rtl=$rtl',
              );
            }
          }
        }
      });
    }
  });

  group('HijriCalendarPage', () {
    testWidgets('selecting a day moves the details to that day', (
      tester,
    ) async {
      viewport(tester, const Size(390, 1200));
      await tester.pumpWidget(app(const HijriCalendarPage()));
      await settle(tester);

      // Day 1 of whatever month this is: its details header appears once.
      await tester.tap(find.text('١').first);
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('هـ'), findsWidgets);
    });

    testWidgets('the arrow buttons change the month', (tester) async {
      viewport(tester, const Size(390, 1200));
      await tester.pumpWidget(app(const HijriCalendarPage()));
      await settle(tester);

      Finder title() => find.byWidgetPredicate(
        (w) =>
            w is Text &&
            (w.data ?? '').contains('هـ') &&
            w.style?.fontSize == 21,
      );
      final before = tester.widget<Text>(title().first).data;
      await tester.tap(
        find.byIcon(Icons.chevron_left_rounded),
      ); // next, in Arabic
      await settle(tester);
      final after = tester.widget<Text>(title().first).data;
      expect(after, isNot(before));
    });
  });

  group('MosqueRadar', () {
    testWidgets('draws every mosque of the list without overflowing', (
      tester,
    ) async {
      viewport(tester, const Size(320, 640));
      await tester.pumpWidget(
        app(
          Scaffold(
            body: MosqueRadar(
              radiusMetres: 2000,
              mosques: [
                for (var i = 0; i < 12; i++)
                  NearbyMosque(
                    osmType: 'node',
                    osmId: i,
                    latitude: 0,
                    longitude: 0,
                    distanceMetres: 100.0 + i * 150,
                    bearing: i * 31.0,
                  ),
              ],
            ),
          ),
        ),
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  });

  group('NearbyMosquesPage', () {
    testWidgets('lists the mosques with their names', (tester) async {
      viewport(tester, const Size(390, 1200));
      await tester.pumpWidget(app(const NearbyMosquesPage()));
      await settle(tester);

      expect(find.text('مسجد الرحمن'), findsOneWidget);
      expect(find.text('مسجد التوحيد'), findsOneWidget);
      // On a build with no map, the plan of the same list stands in for it.
      expect(find.byType(MosqueRadar), findsOneWidget);
    });
  });

  group('PrayerLogCard', () {
    testWidgets('a tap on a prayer records it and ticks it', (tester) async {
      viewport(tester, const Size(390, 844));
      await tester.pumpWidget(
        app(
          const Scaffold(body: SingleChildScrollView(child: PrayerLogCard())),
        ),
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.mosque), findsNothing);

      await tester.tap(find.text('الفجر'));
      await settle(tester);

      final prefs = await SharedPreferences.getInstance();
      final today = PrayerLogStore.read(prefs, DateTime.now());
      expect(today.recordFor('fajr').isPrayed, isTrue);
      expect(find.byIcon(Icons.check_rounded), findsWidgets);
    });
  });
}
