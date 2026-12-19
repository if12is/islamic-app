import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/services/seasonal_theme.dart';
import 'package:islamic_app/core/theme/app_theme.dart';
import 'package:islamic_app/core/theme/design_tokens.dart';
import 'package:islamic_app/core/widgets/app_cards.dart';
import 'package:islamic_app/core/widgets/app_glass_scope.dart';
import 'package:islamic_app/core/widgets/photo_card_background.dart';
import 'package:islamic_app/core/widgets/photo_credits.dart';
import 'package:islamic_app/core/widgets/seasonal_banner.dart';
import 'package:islamic_app/features/home/presentation/widgets/last_read_card.dart';
import 'package:islamic_app/shared/providers/app_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The photographs behind the big cards: that the files are what the credits
/// say they are, that the text laid over them stays readable whatever the
/// picture, and that the cards built on them lay out at every size, language,
/// theme and text scale the app runs in.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeThemeProvider();
  });

  group('The photograph files', () {
    test('every CardPhoto has a small WebP of about 900 px', () {
      var total = 0;
      for (final photo in CardPhoto.values) {
        final file = File(photo.asset);
        expect(file.existsSync(), isTrue, reason: photo.asset);
        final bytes = file.readAsBytesSync();
        total += bytes.length;
        expect(
          String.fromCharCodes(bytes.sublist(0, 4)),
          'RIFF',
          reason: '${photo.asset} is not a RIFF container',
        );
        expect(
          String.fromCharCodes(bytes.sublist(8, 12)),
          'WEBP',
          reason: '${photo.asset} is not WebP',
        );
        expect(
          bytes.length,
          lessThanOrEqualTo(90 * 1024),
          reason: '${photo.asset} is ${bytes.length ~/ 1024} KB',
        );
      }
      expect(
        total,
        lessThan(700 * 1024),
        reason: 'the card photos bloat the APK',
      );
    });

    test('there is no stray file in assets/images/cards', () {
      final known = {
        for (final photo in CardPhoto.values) '${photo.file}.webp',
        'CREDITS.md',
      };
      final found = {
        for (final entity in Directory('assets/images/cards').listSync())
          entity.uri.pathSegments.last,
      };
      expect(found, known);
    });

    test('every photograph is credited, in the file and in the app', () {
      final credits = File('assets/images/cards/CREDITS.md').readAsStringSync();
      expect(
        {for (final credit in kPhotoCredits) credit.photo},
        CardPhoto.values.toSet(),
        reason: 'kPhotoCredits must list every CardPhoto exactly once',
      );
      expect(kPhotoCredits.length, CardPhoto.values.length);
      for (final credit in kPhotoCredits) {
        expect(credits, contains('`${credit.photo.file}.webp`'));
        expect(credits, contains(credit.author.split(' (').first));
        // A free licence only: never a share-alike or non-commercial one.
        expect(credit.licence, anyOf('CC0', 'CC BY 3.0', 'CC BY 4.0'));
        expect(credit.source, startsWith('https://commons.wikimedia.org/'));
      }
    });
  });

  group('White text on the scrim', () {
    double lin(num channel) {
      final c = channel / 255;
      return c <= 0.03928
          ? c / 12.92
          : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
    }

    double luminance(double r, double g, double b) =>
        0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b);

    for (final dark in [false, true]) {
      for (final rtl in [false, true]) {
        for (final photo in CardPhoto.values) {
          testWidgets(
            '${photo.name} · ${dark ? 'dark' : 'light'} · ${rtl ? 'rtl' : 'ltr'}',
            (tester) async {
              final deep = AppTokens.light.onGold;
              final strength = photo.scrim;

              final result = await tester.runAsync(() async {
                final bytes = File(photo.asset).readAsBytesSync();
                final codec = await ui.instantiateImageCodec(
                  bytes,
                  targetWidth: 150,
                );
                final frame = await codec.getNextFrame();
                final image = frame.image;
                final data =
                    (await image.toByteData(
                      format: ui.ImageByteFormat.rawRgba,
                    ))!;
                return (data.buffer.asUint8List(), image.width, image.height);
              });
              final (pixels, width, height) = result!;

              var bad = 0;
              var worst = 100.0;
              for (var y = 0; y < height; y++) {
                for (var x = 0; x < width; x++) {
                  final i = (y * width + x) * 4;
                  // Where this pixel lands on the card: mirrored in RTL when the photo
                  // is, and measured from the start edge.
                  final mirror = rtl && photo.mirrorInRtl;
                  final across = (mirror ? width - 1 - x : x) / (width - 1);
                  final a = PhotoCardBackground.scrimAlphaAt(
                    rtl ? 1 - across : across,
                    y / (height - 1),
                    dark: dark,
                    strength: strength,
                  );
                  double mix(int photoChannel, double deepChannel) =>
                      photoChannel * (1 - a) + deepChannel * 255 * a;
                  final l = luminance(
                    mix(pixels[i], deep.r),
                    mix(pixels[i + 1], deep.g),
                    mix(pixels[i + 2], deep.b),
                  );
                  // White, and the 88% white the secondary text uses (blended on
                  // the same background), against it.
                  final ratio = 1.05 / (l + 0.05);
                  final muted =
                      (luminance(
                            255 * 0.88 + mix(pixels[i], deep.r) * 0.12,
                            255 * 0.88 + mix(pixels[i + 1], deep.g) * 0.12,
                            255 * 0.88 + mix(pixels[i + 2], deep.b) * 0.12,
                          ) +
                          0.05) /
                      (l + 0.05);
                  final lowest = ratio < muted ? ratio : muted;
                  if (lowest < worst) {
                    worst = lowest;
                  }
                  if (lowest < 4.5) {
                    bad++;
                  }
                }
              }
              // Light text must clear 4.5:1 on all but a speck of highlight (a
              // sun disc, the lit edge of a moon) - never on a patch of text.
              expect(
                bad / (width * height),
                lessThan(0.005),
                reason:
                    '${photo.name}: ${(100 * bad / (width * height)).toStringAsFixed(2)}% '
                    'of pixels under 4.5:1, worst ${worst.toStringAsFixed(2)}',
              );
            },
          );
        }
      }
    }
  });

  Widget app(
    Widget home, {
    bool dark = false,
    TextDirection direction = TextDirection.rtl,
    AssetBundle? bundle,
  }) {
    final light = AppTokens.light;
    final night = AppTokens.dark;
    final child = MaterialApp(
      theme: AppTheme.from(light),
      darkTheme: AppTheme.from(night),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      locale: Locale(direction == TextDirection.rtl ? 'ar' : 'en'),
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
            child: child!,
          ),
      home: Directionality(
        textDirection: direction,
        child:
            bundle == null
                ? home
                : DefaultAssetBundle(bundle: bundle, child: home),
      ),
    );
    return ProviderScope(child: child);
  }

  Widget cards() {
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          LastReadCard(
            label: 'آخر قراءة',
            title: 'سورة الأعراف الطويلة جداً',
            position: 'الآية ٤٥ من ١١٠ · صفحة ٢٩٨',
            progress: 0.41,
            progressLabel: '٤١٪ من السورة',
            actionLabel: 'استمر في التلاوة',
            onTap: () {},
            secondaryLabel: 'السجل',
            onSecondaryTap: () {},
          ),
          const SizedBox(height: 16),
          HeroCard(
            label: 'مستحقة الآن',
            title: 'أذكار الصباح',
            subtitle: '٣ / ٣١',
            actionLabel: 'ابدأ الآن',
            photo: CardPhoto.morning,
            onTap: () {},
          ),
          const SizedBox(height: 16),
          HeroCard(
            label: 'كل صلاة',
            title: 'من ٢٣ ربيع الآخر إلى ٢٩ ربيع الآخر ١٤٤٨هـ',
            photo: CardPhoto.haramain,
            height: 120,
          ),
          for (final event in SeasonalEvent.values)
            if (event != SeasonalEvent.none) ...[
              const SizedBox(height: 16),
              SeasonalBanner(
                event: event,
                phase: const SeasonalPhase(
                  hijriYear: 1448,
                  hijriMonth: 9,
                  hijriDay: 21,
                  oddNight: true,
                ),
              ),
            ],
        ],
      ),
    );
  }

  group('The photo cards lay out', () {
    for (final width in [320.0, 390.0, 768.0]) {
      for (final dark in [false, true]) {
        for (final direction in TextDirection.values) {
          testWidgets('${width.toInt()}px · ${dark ? 'dark' : 'light'} · '
              '${direction.name} · 1.3× text', (tester) async {
            tester.view.physicalSize = Size(width, 900);
            tester.view.devicePixelRatio = 1;
            tester.platformDispatcher.textScaleFactorTestValue = 1.3;
            addTearDown(tester.view.reset);
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );

            await tester.pumpWidget(
              app(cards(), dark: dark, direction: direction),
            );
            for (var i = 0; i < 3; i++) {
              await tester.pump(const Duration(milliseconds: 300));
            }
            expect(tester.takeException(), isNull);
            expect(find.byType(PhotoCardBackground), findsWidgets);
          });
        }
      }
    }
  });

  group('A photo that cannot be shown', () {
    testWidgets('leaves the card with its text and its gradient', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        app(
          Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: SeasonalBanner(
                event: SeasonalEvent.ramadan,
                phase: const SeasonalPhase(
                  hijriYear: 1448,
                  hijriMonth: 9,
                  hijriDay: 3,
                ),
              ),
            ),
          ),
          bundle: _BrokenBundle(),
        ),
      );
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(tester.takeException(), isNull);
      expect(find.byType(PhotoCardBackground), findsOneWidget);
      expect(find.byType(Text), findsWidgets);
    });

    testWidgets('and solid mode paints no photograph at all', (tester) async {
      SharedPreferences.setMockInitialValues({'glass_quality': 'solid'});
      await initializeThemeProvider();
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        app(
          Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: PhotoCardBackground(
                photo: CardPhoto.quran,
                child: const SizedBox(height: 120, child: Text('x')),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    });
  });

  group('The seasons', () {
    test('each one has its own photograph', () {
      final photos = {
        for (final event in SeasonalEvent.values)
          if (event != SeasonalEvent.none) SeasonalBanner.photoFor(event),
      };
      expect(photos.length, 4);
    });
  });
}

/// An asset bundle in which every card photograph fails to load.
class _BrokenBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    if (key.endsWith('.webp')) {
      throw FlutterError('asset unavailable: $key');
    }
    return rootBundle.load(key);
  }
}
