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

/// The surah title in four Mushaf-style shapes, in every reading theme, at
/// every size the app runs in, in both directions and both app themes; the
/// settings that carry the choice, including what an install that predates
/// them has stored; and the promise that the reading surface itself — the
/// width of the text, the verse markers — is exactly what it was without them.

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

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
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

  group('Every title shape draws in every theme', () {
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
              await tester.pumpWidget(
                app(
                  Builder(
                    builder: (context) {
                      final palette = ReaderSettings.paletteOf(theme, context);
                      return Scaffold(
                        backgroundColor: palette.background,
                        body: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              for (final shape in MushafTitleShape.values) ...[
                                SurahTitle(
                                  shape: shape,
                                  palette: palette.ornament,
                                  name: 'آل عمران',
                                  subtitle: '٢٠٠ آية',
                                  nameStyle: TextStyle(
                                    fontSize: 21,
                                    color: palette.text,
                                  ),
                                  subtitleStyle: TextStyle(
                                    fontSize: 11,
                                    color: palette.accent,
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              SizedBox(
                                width: 90,
                                child: ReaderThemeSwatch(
                                  palette: palette,
                                  theme: theme,
                                ),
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

    testWidgets('a long surah name scales down instead of overflowing', (
      tester,
    ) async {
      viewport(tester, const Size(320, 640));
      await tester.pumpWidget(
        app(
          Builder(
            builder: (context) {
              final palette = ReaderSettings.paletteOf(
                ReaderTheme.mushafGreen,
                context,
              );
              return Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SurahTitle(
                    shape: MushafTitleShape.plaque,
                    palette: palette.ornament,
                    name: 'الْمُرْسَلَاتِ وَالنَّازِعَاتِ وَالطَّارِقِ',
                    subtitle: '٥٠ آية · مكية',
                    nameStyle: const TextStyle(fontSize: 21),
                    subtitleStyle: const TextStyle(fontSize: 11),
                  ),
                ),
              );
            },
          ),
          dark: false,
          rtl: true,
          textScale: 1.4,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('the title stays compact at normal text size', (tester) async {
      viewport(tester, const Size(390, 844));
      await tester.pumpWidget(
        app(
          Builder(
            builder: (context) {
              final palette = ReaderSettings.paletteOf(
                ReaderTheme.light,
                context,
              );
              return Scaffold(
                body: Align(
                  alignment: Alignment.topCenter,
                  child: SurahTitle(
                    key: const ValueKey('title'),
                    shape: MushafTitleShape.arch,
                    palette: palette.ornament,
                    name: 'الفاتحة',
                    subtitle: '٧ آيات',
                    nameStyle: const TextStyle(fontSize: 21),
                    subtitleStyle: const TextStyle(fontSize: 11),
                  ),
                ),
              );
            },
          ),
          dark: false,
          rtl: true,
        ),
      );
      await tester.pump();
      expect(tester.getSize(find.byKey(const ValueKey('title'))).height, 70);
    });
  });

  group('The reader keeps its full reading width', () {
    // What the text block was before the title was ever styled: the screen,
    // less the page margin (16) and the card padding (16) on each side.
    double textWidth(WidgetTester tester) {
      final texts =
          tester
              .widgetList<RichText>(find.byType(RichText))
              .where((w) => w.text.toPlainText().length > 40)
              .toList();
      expect(texts, isNotEmpty);
      final box = tester.getSize(find.byWidget(texts.first));
      return box.width;
    }

    for (final width in const [320.0, 390.0, 768.0]) {
      testWidgets(
        '@${width.toInt()}: every title style leaves the width alone',
        (tester) async {
          final widths = <String, double>{};
          for (final style in ReaderTitleStyle.values) {
            SharedPreferences.setMockInitialValues({
              AppConstants.readerSettingsKey: jsonEncode({
                'theme': 'mushafGreen',
                'titleStyle': style.name,
              }),
              'reader_tour_dismissed': true,
            });
            await initializeThemeProvider();
            viewport(tester, Size(width, 844));
            await tester.pumpWidget(
              app(
                const SurahReaderPage(surahNumber: 1),
                dark: false,
                rtl: true,
              ),
            );
            await tester.pump(const Duration(seconds: 1));
            await tester.pump(const Duration(seconds: 1));
            expect(tester.takeException(), isNull);
            widths[style.name] = textWidth(tester);
          }
          // Exactly the pre-ornament layout: screen - 2 x 16 - 2 x 16.
          for (final entry in widths.entries) {
            expect(
              entry.value,
              width - 64,
              reason: '${entry.key}: the text block must keep its full width',
            );
          }
        },
      );
    }

    testWidgets('the verse markers are the plain ﴿n﴾ text', (tester) async {
      viewport(tester, const Size(390, 844));
      await tester.pumpWidget(
        app(const SurahReaderPage(surahNumber: 1), dark: false, rtl: true),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      final plain =
          tester
              .widgetList<RichText>(find.byType(RichText))
              .map((w) => w.text.toPlainText())
              .join();
      expect(plain, contains('﴿١﴾'));
      expect(plain, contains('﴿٧﴾'));
    });

    for (final theme in ReaderTheme.values) {
      for (final style in [ReaderTitleStyle.auto, ReaderTitleStyle.plain]) {
        testWidgets('${theme.name} / ${style.name} renders at 320 and 390', (
          tester,
        ) async {
          SharedPreferences.setMockInitialValues({
            AppConstants.readerSettingsKey: jsonEncode({
              'theme': theme.name,
              'titleStyle': style.name,
            }),
            'reader_tour_dismissed': true,
          });
          await initializeThemeProvider();
          for (final size in const [Size(320, 640), Size(390, 844)]) {
            viewport(tester, size);
            await tester.pumpWidget(
              app(
                const SurahReaderPage(surahNumber: 2),
                dark: theme == ReaderTheme.dark,
                rtl: true,
                textScale: 1.3,
              ),
            );
            await tester.pump(const Duration(seconds: 1));
            await tester.pump(const Duration(seconds: 1));
            expect(tester.takeException(), isNull);
            expect(
              find.byType(SurahTitle),
              style == ReaderTitleStyle.plain ? findsNothing : findsOneWidget,
            );
          }
        });
      }
    }
  });

  group('The settings sheet offers the title styles', () {
    for (final rtl in const [true, false]) {
      testWidgets('swatches ${rtl ? 'ar' : 'en'}', (tester) async {
        viewport(tester, const Size(320, 4000));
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
        expect(
          find.byType(TitleStyleSwatch),
          // Seven page swatches and six title styles.
          findsNWidgets(7 + ReaderTitleStyle.values.length),
        );
      });
    }
  });

  group('Stored settings', () {
    test('every theme and title style survives a round trip', () {
      for (final theme in ReaderTheme.values) {
        for (final style in ReaderTitleStyle.values) {
          final back = ReaderSettings.fromJson(
            jsonDecode(
                  jsonEncode(
                    const ReaderSettings()
                        .copyWith(theme: theme, titleStyle: style)
                        .toJson(),
                  ),
                )
                as Map,
          );
          expect(back.theme, theme);
          expect(back.titleStyle, style);
        }
      }
    });

    test('an install that predates the title styles keeps its theme', () {
      for (final name in ['auto', 'light', 'sepia', 'dark', 'green']) {
        final settings = ReaderSettings.fromJson({'theme': name});
        expect(settings.theme.name, name);
        expect(settings.titleStyle, ReaderTitleStyle.auto);
      }
    });

    test('the earlier boolean switch migrates', () {
      expect(
        ReaderSettings.fromJson({'showOrnaments': false}).titleStyle,
        ReaderTitleStyle.plain,
      );
      expect(
        ReaderSettings.fromJson({'showOrnaments': true}).titleStyle,
        ReaderTitleStyle.auto,
      );
    });

    test('names this build does not know fall back safely', () {
      final settings = ReaderSettings.fromJson({
        'theme': 'tomorrowsTheme',
        'titleStyle': 'tomorrowsStyle',
      });
      expect(settings.theme, ReaderTheme.auto);
      expect(settings.titleStyle, ReaderTitleStyle.auto);
    });

    test('automatic follows the page; a chosen shape does not', () {
      for (final theme in ReaderTheme.values) {
        expect(
          MushafTitleShape.resolve(ReaderTitleStyle.auto, theme),
          MushafTitleShape.autoFor(theme),
        );
        expect(
          MushafTitleShape.resolve(ReaderTitleStyle.khatam, theme),
          MushafTitleShape.khatam,
        );
        expect(MushafTitleShape.resolve(ReaderTitleStyle.plain, theme), isNull);
      }
      // The page colours really do use different shapes.
      final shapes = {
        for (final theme in ReaderTheme.values) MushafTitleShape.autoFor(theme),
      };
      expect(shapes.length, MushafTitleShape.values.length);
    });

    test('the choice persists', () async {
      SharedPreferences.setMockInitialValues({});
      await initializeThemeProvider();
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(readerSettingsProvider.notifier);
      await notifier.setTheme(ReaderTheme.mushafBlue);
      await notifier.setTitleStyle(ReaderTitleStyle.bar);

      final stored = readStoredReaderSettings();
      expect(stored.theme, ReaderTheme.mushafBlue);
      expect(stored.titleStyle, ReaderTitleStyle.bar);
    });
  });

  group('Legibility', () {
    testWidgets('the Quran text and the title name clear AAA everywhere', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          Builder(
            builder: (context) {
              for (final theme in ReaderTheme.values) {
                final p = ReaderSettings.paletteOf(theme, context);
                for (final ground in [
                  p.surface,
                  p.background,
                  p.ornament.plaque,
                ]) {
                  expect(
                    _contrast(p.text, ground),
                    greaterThanOrEqualTo(7),
                    reason: '${theme.name}: text on $ground',
                  );
                }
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
                expect(p.background.computeLuminance(), greaterThan(0.7));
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
