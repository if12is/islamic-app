import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/share/share_background.dart';
import 'package:islamic_app/core/share/share_palette.dart';
import 'package:islamic_app/core/share/share_photo_catalogue.dart';
import 'package:islamic_app/core/share/share_photos.dart';
import 'package:islamic_app/core/share/share_style.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// WCAG contrast of two opaque colours.
double contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return (x > y ? x + 0.05 : y + 0.05) / (x > y ? y + 0.05 : x + 0.05);
}

/// [fg] (possibly translucent) laid over [bg].
Color over(Color fg, Color bg) => Color.alphaBlend(fg, bg);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Backgrounds', () {
    test('every kind survives being stored and read back', () {
      final all = <ShareBackground>[
        for (final photo in kSharePhotos) ShareBackground.photo(photo.code),
        for (final simple in kShareSimples) ShareBackground.simple(simple.id),
        for (final pattern in SharePattern.values)
          for (final colourway in ShareColorway.values)
            ShareBackground.pattern(pattern, colourway),
      ];
      for (final background in all) {
        expect(ShareBackground.decode(background.encode()), background);
      }
    });

    test('anything this build does not know decodes to nothing', () {
      for (final junk in [
        null,
        '',
        'photo:P99',
        'photo:P27',
        'simple:S99',
        'pattern:nope:ivory',
        'pattern:khatim:neon',
        'video:P01',
      ]) {
        expect(ShareBackground.decode(junk), isNull, reason: '$junk');
      }
    });

    test('the CC BY-SA fanous is not in the library', () {
      expect(SharePhotos.byCode('P27'), isNull);
      expect(kSharePhotos.length, 27);
    });

    test('codes are unique and each photo has a matching group label', () {
      expect(
        {for (final p in kSharePhotos) p.code}.length,
        kSharePhotos.length,
      );
      expect(SharePhotoGroup.values.length, 10);
    });
  });

  group('Shapes', () {
    test('sizes are the ones the approved design lists', () {
      expect(ShareRatio.story.size, const Size(1080, 1920));
      expect(ShareRatio.post.size, const Size(1080, 1350));
      expect(ShareRatio.square.size, const Size(1080, 1080));
      expect(ShareRatio.wide.size, const Size(1920, 1080));
      expect(ShareRatio.story.safeTop, 168);
      expect(ShareRatio.story.safeBottom, 176);
      expect(ShareRatio.stills, isNot(contains(ShareRatio.wide)));
    });

    test('the aspect of each shape is its label', () {
      expect(ShareRatio.story.aspect, closeTo(9 / 16, 0.001));
      expect(ShareRatio.post.aspect, closeTo(4 / 5, 0.001));
      expect(ShareRatio.wide.aspect, closeTo(16 / 9, 0.001));
    });
  });

  group('Legibility', () {
    // Every ink that can sit on a plain or patterned ground must clear 4.5:1
    // on both ends of the ground's gradient: the type and the secondary type.
    void check(String name, Color top, Color bottom, ShareInk ink) {
      final colours = ShareInkColors.of(ink);
      for (final bg in [top, bottom]) {
        expect(
          contrast(colours.text, bg),
          greaterThanOrEqualTo(4.5),
          reason: '$name text',
        );
        expect(
          contrast(over(colours.muted, bg), bg),
          greaterThanOrEqualTo(4.5),
          reason: '$name muted',
        );
        // The accent sets the chip (40 px display type) and the ornaments:
        // large text and graphics, which WCAG holds to 3:1.
        expect(
          contrast(colours.accent, bg),
          greaterThanOrEqualTo(3),
          reason: '$name accent',
        );
      }
    }

    for (final simple in kShareSimples) {
      test('${simple.id} ${simple.en}: its ink reads on it', () {
        check(simple.id, simple.top, simple.bottom, simple.ink);
      });
    }

    for (final colourway in ShareColorway.values) {
      test(
        'colourway ${colourway.name}: its ink reads under every pattern',
        () {
          final s = ShareColorwayStyle.of(colourway);
          check(colourway.name, s.top, s.bottom, s.ink);
          // The pattern is a texture, not text: it stays behind the type.
          expect(
            contrast(over(s.stroke.withValues(alpha: s.opacity), s.top), s.top),
            lessThan(2.2),
          );
        },
      );
    }

    test('the paper table keeps its own readable ink', () {
      const fill = ShareInkColors.paperFill;
      final base = over(fill, const Color(0xFF808080));
      expect(contrast(ShareInkColors.paperText, base), greaterThanOrEqualTo(7));
      expect(
        contrast(ShareInkColors.paperMuted, base),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contrast(ShareInkColors.paperHeadText, ShareInkColors.paperHead),
        greaterThanOrEqualTo(4.5),
      );
    });
  });

  group('Photographs', () {
    test('every photograph is a bundled WebP, credited in the file', () {
      final credits = File('assets/images/share/CREDITS.md').readAsStringSync();
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('- assets/images/share/'));
      var total = 0;
      for (final photo in kSharePhotos) {
        final file = File(photo.asset);
        expect(file.existsSync(), isTrue, reason: photo.asset);
        final bytes = file.readAsBytesSync();
        total += bytes.length;
        expect(
          String.fromCharCodes(bytes.sublist(0, 4)),
          'RIFF',
          reason: photo.asset,
        );
        expect(
          String.fromCharCodes(bytes.sublist(8, 12)),
          'WEBP',
          reason: photo.asset,
        );
        expect(credits, contains('`${photo.file}.webp`'));
        expect(credits, contains(photo.author));
        expect(photo.source, startsWith('https://'));
        expect(photo.licence, anyOf('Unsplash License', 'CC0 1.0'));
      }
      expect(
        total,
        lessThan(2.8 * 1024 * 1024),
        reason: 'the photos bloat the APK',
      );
    });

    test('there is no stray file in assets/images/share', () {
      final known = {
        for (final photo in kSharePhotos) '${photo.file}.webp',
        'CREDITS.md',
      };
      final found = {
        for (final entity in Directory('assets/images/share').listSync())
          entity.uri.pathSegments.last,
      };
      expect(found, known);
    });

    // The measured scrim in the catalogue must still be what the pictures
    // need: re-measure the shipped files and compare.
    double lin(int c) {
      final v = c / 255;
      return v <= 0.04045
          ? v / 12.92
          : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    }

    for (final photo in kSharePhotos) {
      test('${photo.code}: the stored scrim keeps its ink at 4.5:1', () async {
        final pixels =
            await (() async {
              final codec = await ui.instantiateImageCodec(
                File(photo.asset).readAsBytesSync(),
                targetWidth: 48,
                targetHeight: 48,
              );
              final image = (await codec.getNextFrame()).image;
              final data =
                  (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
              return data.buffer.asUint8List();
            })();
        double luminance(int x, int y) {
          final i = (y * 48 + x) * 4;
          return 0.2126 * lin(pixels[i]) +
              0.7152 * lin(pixels[i + 1]) +
              0.0722 * lin(pixels[i + 2]);
        }

        List<double> region(double x0, double y0, double x1, double y1) {
          final out = <double>[];
          for (var y = (y0 * 48).toInt(); y < (y1 * 48).toInt(); y++) {
            for (var x = (x0 * 48).toInt(); x < (x1 * 48).toInt(); x++) {
              out.add(luminance(x, y));
            }
          }
          return out..sort();
        }

        void expectLegible(
          String name,
          List<double> values,
          ShareScrim stored,
        ) {
          final hi = values[(values.length * 0.9).toInt()];
          final lo = values[(values.length * 0.1).toInt()];
          // The black scrim light type needs, and the white veil dark type needs.
          final needLight = hi > 0.183 ? 1 - 0.183 / hi : 0.0;
          final needDark = lo < 0.247 ? (0.247 - lo) / (1 - lo) : 0.0;
          final stored0 = stored.alphaFor(stored.ink);
          final need = stored.ink == ShareInk.light ? needLight : needDark;
          expect(
            stored0,
            greaterThanOrEqualTo(need.clamp(0.0, 0.8) - 0.07),
            reason: '${photo.code} $name: stored $stored0, needs $need',
          );
        }

        expectLegible('centre', region(.08, .2, .92, .8), photo.centre);
        expectLegible('bottom', region(.05, .5, .95, 1), photo.bottom);
      });
    }
  });

  group('Remembering choices', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('a surface nobody has touched shows its own default', () async {
      final prefs = await SharedPreferences.getInstance();
      for (final surface in ShareSurface.values) {
        expect(ShareStyleStore.hasSaved(prefs, surface), isFalse);
        expect(ShareStyleStore.read(prefs, surface), surface.defaults);
      }
    });

    test('every choice comes back as it was left, per surface', () async {
      final prefs = await SharedPreferences.getInstance();
      final style = const ShareStyle(
        background: ShareBackground.pattern(
          SharePattern.lattice,
          ShareColorway.night,
        ),
        layout: ShareLayout.framed,
        ratio: ShareRatio.story,
        font: ShareFont.ruqaa,
        fontSize: 61,
        scrim: 1.25,
        ink: ShareInk.light,
        blur: 6,
        photoX: -0.4,
        photoY: 0.3,
        photoZoom: 1.8,
        showTranslation: true,
        showSource: false,
        showOrnament: false,
        showMark: false,
        showCount: false,
        westernDigits: true,
        extras: {'table': 'flat', 'odd': 'off'},
      );
      await ShareStyleStore.write(prefs, ShareSurface.ayah, style);

      expect(ShareStyleStore.hasSaved(prefs, ShareSurface.ayah), isTrue);
      expect(ShareStyleStore.read(prefs, ShareSurface.ayah), style);
      // Another surface is untouched.
      expect(ShareStyleStore.hasSaved(prefs, ShareSurface.azkar), isFalse);
      expect(
        ShareStyleStore.read(prefs, ShareSurface.azkar),
        ShareSurface.azkar.defaults,
      );
    });

    test('a corrupt or foreign value falls back instead of throwing', () async {
      SharedPreferences.setMockInitialValues({
        ShareSurface.ayah.prefsKey: '{not json',
        ShareSurface.azkar.prefsKey:
            '{"bg":"photo:P99","layout":"spiral","ratio":9,"scrim":99,"blur":-4,"zoom":"x"}',
      });
      final prefs = await SharedPreferences.getInstance();
      expect(
        ShareStyleStore.read(prefs, ShareSurface.ayah),
        ShareSurface.ayah.defaults,
      );
      final azkar = ShareStyleStore.read(prefs, ShareSurface.azkar);
      expect(azkar.background, ShareSurface.azkar.defaults.background);
      expect(azkar.layout, ShareSurface.azkar.defaults.layout);
      expect(azkar.scrim, ShareStyle.maxScrim);
      expect(azkar.blur, 0);
      expect(azkar.photoZoom, 1);
    });

    test('the auto ink and scrim come from the photograph, not the user', () {
      const style = ShareStyle(background: ShareBackground.photo('P05'));
      final photo = SharePhotos.byCode('P05')!;
      expect(style.resolvedInk, photo.centre.ink);
      expect(
        style.scrimAlpha,
        closeTo(photo.centre.alphaFor(photo.centre.ink), 0.001),
      );
      expect(style.copyWith(scrim: 0).scrimAlpha, 0);
      expect(
        style.copyWith(layout: ShareLayout.bottom).photoScrim,
        photo.bottom,
      );
      expect(
        const ShareStyle(background: ShareBackground.simple('S01')).scrimAlpha,
        0,
      );
    });
  });
}
