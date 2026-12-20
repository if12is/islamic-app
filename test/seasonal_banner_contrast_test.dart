import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/core/services/seasonal_theme.dart';
import 'package:islamic_app/core/widgets/photo_card_background.dart';
import 'package:islamic_app/core/widgets/seasonal_banner.dart';
import 'package:islamic_app/core/widgets/seasonal_banner_art.dart';

/// The hybrid banners put white text over a photograph, a tint in the season's
/// colours and a scrim on the text side. This lays those same layers over the
/// real picture, pixel by pixel, and measures the text against what is left —
/// the same way `photo_card_test.dart` does for the plain cards. (Weakest case
/// measured: the first ten of Dhul-Hijjah on its sandy photograph, about 5.7:1.)
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  double lin(num channel) {
    final c = channel / 255;
    return c <= 0.03928
        ? c / 12.92
        : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }

  double luminance(num r, num g, num b) =>
      0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b);

  // The banner in design space: 350 x 176, the photograph covering it.
  const w = 352;
  const h = 176;

  /// The tint at a pixel: the CSS-angle gradient the painter draws.
  List<double> tintAt(BannerTint tint, int x, int y) {
    final a = tint.degrees * math.pi / 180;
    final dx = math.sin(a);
    final dy = -math.cos(a);
    final length = (w * dx).abs() + (h * dy).abs();
    final t =
        (((x - w / 2) * dx + (y - h / 2) * dy) / length + 0.5).clamp(0.0, 1.0);
    for (var i = 0; i < tint.stops.length - 1; i++) {
      if (t <= tint.stops[i + 1]) {
        final u = (t - tint.stops[i]) / (tint.stops[i + 1] - tint.stops[i]);
        final c0 = tint.colors[i];
        final c1 = tint.colors[i + 1];
        double mix(double p, double q) => p + (q - p) * u;
        return [
          mix(c0.r, c1.r) * 255,
          mix(c0.g, c1.g) * 255,
          mix(c0.b, c1.b) * 255,
          mix(c0.a, c1.a),
        ];
      }
    }
    final c = tint.colors.last;
    return [c.r * 255, c.g * 255, c.b * 255, c.a];
  }

  Future<(List<int>, int, int)> decode(CardPhoto photo) async {
    final bytes = File(photo.asset).readAsBytesSync();
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: w);
    final image = (await codec.getNextFrame()).image;
    final data = (await image.toByteData())!;
    return (data.buffer.asUint8List(), image.width, image.height);
  }

  final cases = <(String, SeasonalEvent, bool)>[
    ('ramadan', SeasonalEvent.ramadan, false),
    ('last ten', SeasonalEvent.lastTenNights, false),
    ('eid al-fitr', SeasonalEvent.eidFitr, false),
    ('dhul-hijjah', SeasonalEvent.dhulHijjah, false),
    ('arafah', SeasonalEvent.dhulHijjah, true),
    ('eid al-adha', SeasonalEvent.eidAdha, false),
  ];

  for (final (name, event, arafah) in cases) {
    for (final dark in [false, true]) {
      test('$name · ${dark ? 'dark' : 'light'}: the text stays readable', () async {
        final photo = SeasonalBanner.photoFor(event);
        final (pixels, iw, ih) = await decode(photo);
        final tint = SeasonalBannerArt.tint(event, arafah: arafah, dark: dark);
        final scrim = SeasonalBannerArt.textScrim(event, arafah: arafah);

        // Where the text sits, in an RTL layout (the text column hugs the right
        // edge): title and subtitle, then the pill, then the extra line.
        const regions = [
          ('title and subtitle', 150, 18, 332, 92, 0xFFFFFF, 1.0),
          ('pill', 215, 94, 332, 118, 0xFFE3A1, 0.7),
          ('extra line', 150, 118, 332, 160, 0xFFE9B0, 1.0),
        ];

        for (final (label, x0, y0, x1, y1, ink, backdrop) in regions) {
          if (label == 'extra line' && event != SeasonalEvent.eidFitr) {
            continue;
          }
          final ratios = <double>[];
          for (var y = y0; y < y1; y++) {
            for (var x = x0; x < x1; x++) {
              // The photograph, mirrored when the card mirrors it in RTL.
              final mirrored = photo.mirrorInRtl;
              final px = (mirrored ? iw - 1 - x : x).clamp(0, iw - 1);
              final py = y.clamp(0, ih - 1);
              final i = (py * iw + px) * 4;
              var r = pixels[i].toDouble();
              var g = pixels[i + 1].toDouble();
              var b = pixels[i + 2].toDouble();

              final t = tintAt(tint, x, y);
              r = r * (1 - t[3]) + t[0] * t[3];
              g = g * (1 - t[3]) + t[1] * t[3];
              b = b * (1 - t[3]) + t[2] * t[3];

              // The text scrim: from the text edge (right) 100% -> 40% at 55%
              // -> 0 at 80% of the width.
              final across = 1 - x / w;
              final s = across <= 0.55
                  ? scrim + (scrim * 0.4 - scrim) * (across / 0.55)
                  : across <= 0.8
                  ? scrim * 0.4 * (1 - (across - 0.55) / 0.25)
                  : 0.0;
              r *= 1 - s;
              g *= 1 - s;
              b *= 1 - s;

              r *= backdrop;
              g *= backdrop;
              b *= backdrop;

              final l = luminance(r, g, b);
              final ink0 = luminance(
                (ink >> 16) & 0xFF,
                (ink >> 8) & 0xFF,
                ink & 0xFF,
              );
              ratios.add((ink0 + 0.05) / (l + 0.05));
            }
          }
          ratios.sort();
          final p5 = ratios[(ratios.length * 0.05).floor()];
          expect(
            p5,
            greaterThanOrEqualTo(4.5),
            reason: '$name $label: 5th-percentile contrast ${p5.toStringAsFixed(2)}',
          );
        }
      });
    }
  }
}


