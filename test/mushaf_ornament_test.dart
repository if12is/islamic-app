import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/constants/app_constants.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/features/quran/data/bookmark_store.dart';
import 'package:islamic_app/features/quran/presentation/pages/surah_reader_page.dart';
import 'package:islamic_app/features/quran/presentation/providers/bookmarks_provider.dart';
import 'package:islamic_app/features/quran/presentation/providers/reader_settings_provider.dart';
import 'package:islamic_app/features/quran/presentation/providers/reading_progress_provider.dart';
import 'package:islamic_app/features/quran/presentation/widgets/mushaf_ornament.dart';
import 'package:islamic_app/features/quran/presentation/widgets/reader_settings_sheet.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Mushaf ornaments — banner, page frame, verse medallions — in every
/// reading theme, at every size the app runs in, in both directions and both
/// app themes; and the settings that carry the choice, including what an
/// install that predates them has stored.

class _NoBookmarks extends BookmarksNotifier {
  @override
  Future<List<QuranBookmark>> build() async => const [];
}

class _FakeProgress extends ReadingProgressNotifier {
  @override
  Future<ReadingSummary> build() async => ReadingSummary.empty;

  @override
  Future<void> recordPage(int page) async {}

  @override
  Future<void> addMinutes(int minutes) async {}
}

double _luminance(Color c) => c.computeLuminance();

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      AppConstants.readerSettingsKey: jsonEncode({'theme': 'light'}),
      'reader_tour_dismissed': true,
    });
    await initializeThemeProvider();
  });

  Widget app(
    Widget home, {
    required bool dark,
    required bool rtl,
    double textScale = 1,
  }) {
    final light = AppTokens.light;
    final night = AppTokens.dark;
    return ProviderScope(
      overrides: [
        readingProgressProvider.overrideWith(_FakeProgress.new),
        bookmarksProvider.overrideWith(_NoBookmarks.new),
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

  group('The ornaments draw in every theme', () {
    for (final theme in ReaderTheme.values) {
      for (final size in const [
        Size(320, 640),
        Size(390, 844),
        Size(768, 1024),
      ]) {
        for (final rtl in const [true, false]) {
          for (final dark in const [false, true]) {
            testWidgets('${theme.name} @${size.width.toInt()} '
                '${rtl ? 'ar' : 'en'} ${dark ? 'dark' : 'light'}', (
              tester,
            ) async {
              viewport(tester, size);
              late ReaderPalette palette;
              await tester.pumpWidget(
                app(
                  Builder(
                    builder: (context) {
                      palette = ReaderSettings.paletteOf(theme, context);
                      return Scaffold(
                        backgroundColor: palette.background,
                        body: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              SurahBanner(
                                palette: palette.ornament,
                                name: 'آل عمران',
                                subtitle: '٢٠٠ آية',
                                nameStyle: TextStyle(
                                  fontSize: 22,
                                  color: palette.text,
                                ),
                                subtitleStyle: TextStyle(
                                  fontSize: 11.5,
                                  color: palette.accent,
                                ),
                              ),
                              const SizedBox(height: 16),
                              MushafFrame(
                                palette: palette.ornament,
                                child: Wrap(
                                  spacing: 4,
                                  children: [
                                    for (final n in const ['١', '٧٦', '٢٨٦'])
                                      VerseMedallion(
                                        palette: palette.ornament,
                                        number: n,
                                        size: 30,
                                        numberStyle: TextStyle(
                                          fontSize: 14,
                                          color: palette.text,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              SizedBox(
                                width: 90,
                                child: ReaderThemeSwatch(palette: palette),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  dark: dark,
                  rtl: rtl,
                  textScale: 1.3,
                ),
              );
              await tester.pump();
              expect(tester.takeException(), isNull);
            });
          }
        }
      }
    }
  });

  group('The reader wears every theme', () {
    for (final theme in ReaderTheme.values) {
      for (final rtl in const [true, false]) {
        testWidgets('${theme.name} ${rtl ? 'ar' : 'en'} @320 and @390', (
          tester,
        ) async {
          SharedPreferences.setMockInitialValues({
            AppConstants.readerSettingsKey: jsonEncode({'theme': theme.name}),
            'reader_tour_dismissed': true,
          });
          await initializeThemeProvider();
          for (final size in const [Size(320, 640), Size(390, 844)]) {
            viewport(tester, size);
            await tester.pumpWidget(
              app(
                const SurahReaderPage(surahNumber: 1),
                dark: false,
                rtl: rtl,
                textScale: 1.3,
              ),
            );
            await tester.pump(const Duration(seconds: 1));
            await tester.pump(const Duration(seconds: 1));
            expect(tester.takeException(), isNull);
            // Al-Fatiha opens a surah, so it carries the banner and a
            // medallion for each of its seven verses.
            expect(find.byType(SurahBanner), findsOneWidget);
            expect(find.byType(MushafFrame), findsOneWidget);
            expect(find.byType(VerseMedallion), findsNWidgets(7));
          }
        });
      }
    }

    testWidgets('with ornaments off the page is plain', (tester) async {
      SharedPreferences.setMockInitialValues({
        AppConstants.readerSettingsKey: jsonEncode({
          'theme': 'mushafGreen',
          'showOrnaments': false,
        }),
        'reader_tour_dismissed': true,
      });
      await initializeThemeProvider();
      viewport(tester, const Size(390, 844));
      await tester.pumpWidget(
        app(const SurahReaderPage(surahNumber: 1), dark: false, rtl: true),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(find.byType(SurahBanner), findsNothing);
      expect(find.byType(MushafFrame), findsNothing);
      expect(find.byType(VerseMedallion), findsNothing);
    });

    testWidgets('a surah opened mid-way is not framed', (tester) async {
      viewport(tester, const Size(390, 844));
      await tester.pumpWidget(
        app(const SurahReaderPage(juzNumber: 30), dark: false, rtl: true),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(find.byType(MushafFrame), findsNothing);
    });
  });

  group('The settings sheet shows the new pages', () {
    for (final rtl in const [true, false]) {
      testWidgets('swatches for all ${ReaderTheme.values.length} themes '
          '${rtl ? 'ar' : 'en'}', (tester) async {
        // Tall, so the lazy list builds the swatches without scrolling.
        viewport(tester, const Size(320, 3000));
        await tester.pumpWidget(
          app(
            const Scaffold(body: ReaderSettingsSheet()),
            dark: false,
            rtl: rtl,
            textScale: 1.3,
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
        expect(find.byType(ReaderThemeSwatch), findsNWidgets(7));
      });
    }
  });

  group('Stored settings', () {
    test('every theme survives a round trip', () {
      for (final theme in ReaderTheme.values) {
        final back = ReaderSettings.fromJson(
          jsonDecode(
                jsonEncode(
                  const ReaderSettings().copyWith(theme: theme).toJson(),
                ),
              )
              as Map,
        );
        expect(back.theme, theme);
      }
    });

    test('the illuminated pages store under their own names', () {
      expect(ReaderTheme.mushafGreen.name, 'mushafGreen');
      expect(ReaderTheme.mushafBlue.name, 'mushafBlue');
    });

    test('an install that predates them keeps its theme', () {
      // Exactly what the previous release wrote: no ornament key at all.
      for (final name in ['auto', 'light', 'sepia', 'dark', 'green']) {
        final settings = ReaderSettings.fromJson({'theme': name});
        expect(settings.theme.name, name);
        expect(settings.showOrnaments, isTrue);
      }
    });

    test('a theme this build does not know falls back to auto', () {
      final settings = ReaderSettings.fromJson({'theme': 'tomorrowsTheme'});
      expect(settings.theme, ReaderTheme.auto);
    });

    test('the ornament switch persists', () async {
      SharedPreferences.setMockInitialValues({});
      await initializeThemeProvider();
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(readerSettingsProvider.notifier);
      await notifier.setTheme(ReaderTheme.mushafBlue);
      await notifier.setShowOrnaments(false);

      final stored = readStoredReaderSettings();
      expect(stored.theme, ReaderTheme.mushafBlue);
      expect(stored.showOrnaments, isFalse);
    });
  });

  group('Legibility', () {
    testWidgets('the Quran text clears AAA on every page', (tester) async {
      await tester.pumpWidget(
        app(
          Builder(
            builder: (context) {
              for (final theme in ReaderTheme.values) {
                final p = ReaderSettings.paletteOf(theme, context);
                expect(
                  _contrast(p.text, p.surface),
                  greaterThanOrEqualTo(7),
                  reason: '${theme.name}: text on the paper',
                );
                expect(
                  _contrast(p.text, p.background),
                  greaterThanOrEqualTo(7),
                  reason: '${theme.name}: text on the ground',
                );
              }
              return const SizedBox();
            },
          ),
          dark: false,
          rtl: true,
        ),
      );
    });

    testWidgets('the illuminated pages are pale and light-chromed', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          Builder(
            builder: (context) {
              for (final theme in [
                ReaderTheme.mushafGreen,
                ReaderTheme.mushafBlue,
              ]) {
                final p = ReaderSettings.paletteOf(theme, context);
                expect(p.isDark, isFalse);
                expect(_luminance(p.background), greaterThan(0.7));
              }
              return const SizedBox();
            },
          ),
          dark: true,
          rtl: false,
        ),
      );
    });
  });
}
