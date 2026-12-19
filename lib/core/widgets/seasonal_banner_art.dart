import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../services/seasonal_theme.dart';
import 'seasonal_ornaments.dart';

/// The drawn half of the seasonal banners.
///
/// A banner is a *hybrid*: the season's real photograph, a tint in the
/// season's colours over it, and the ornaments drawn here on top (the
/// "مزيج" column of the approved comparison). This file is the last two
/// layers. Artwork is recorded once per season/mode into a [ui.Picture] in a
/// 350 × 176 design space and replayed — a banner costs one `drawPicture`.
///
/// Colours are illustration, like the ornament file's, and sit on the same
/// allowlist.
class SeasonalBannerArt {
  SeasonalBannerArt._();

  /// The design space every coordinate below is written in.
  static const Size design = Size(350, 176);

  static final Map<String, ui.Picture> _cache = {};

  /// The ornaments of [event], recorded once.
  static ui.Picture picture(
    SeasonalEvent event, {
    bool arafah = false,
    bool dark = false,
  }) {
    final key = '${event.name}|$arafah';
    return _cache.putIfAbsent(
      key,
      () => OrnamentPicture.record(design, (c) => _draw(c, event, arafah)),
    );
  }

  static void _draw(Canvas c, SeasonalEvent event, bool arafah) {
    const white = Color(0xFFFFFFFF);
    switch (event) {
      case SeasonalEvent.none:
        return;

      case SeasonalEvent.ramadan:
        Orn.glow(
          c,
          const Offset(54, 58),
          60,
          const Color(0xFFF2B33D),
          from: 0.5,
        );
        Orn.crescent(c, 54, 56, 25, const Color(0xFFF6C453));
        Orn.sparkle(c, 92, 40, 7, const Color(0xFFFFE9B0));
        Orn.fairyLights(
          c,
          350,
          6,
          9,
          const [Color(0xFFFFD98A), Color(0xFFFFB86B), Color(0xFFFFE9B0)],
          n: 11,
          glowR: 6,
        );
        c
          ..save()
          ..translate(0, 158);
        Orn.khayamiya(c, 350, 18);
        c.restore();

      case SeasonalEvent.lastTenNights:
        Orn.rosette(
          c,
          95,
          52,
          66,
          const Color(0xFFCFE3FF),
          sw: 0.8,
          op: 0.2,
          petals: 12,
        );
        Orn.glow(
          c,
          const Offset(95, 52),
          46,
          const Color(0xFFFFE29E),
          from: 0.7,
        );
        Orn.star8(c, 95, 52, 21, const Color(0xFFFFE29E));
        Orn.star8(c, 95, 52, 12, const Color(0xFFFFF8DC));
        Orn.crescent(c, 36, 34, 11, const Color(0xFFEFE7D0));

      case SeasonalEvent.eidFitr:
        Orn.glow(
          c,
          const Offset(62, 96),
          58,
          const Color(0xFFFFE9B0),
          from: 0.45,
        );
        Orn.confetti(
          c,
          156,
          176,
          18,
          14,
          const [
            Color(0xFFF0B429),
            white,
            Color(0xFFFF8F7A),
            Color(0xFFB6A6F2),
            Color(0xFF2DD4BF),
          ],
          minY: 30,
          size: 5,
        );
        Orn.crescent(c, 52, 96, 24, const Color(0xFFFFE9B0));
        Orn.star5(c, 88, 78, 8, const Color(0xFFFFE9B0));
        Orn.balloon(c, 112, 118, 12, const Color(0xFFFF8F7A));
        Orn.balloon(c, 80, 140, 10, const Color(0xFFF0B429));
        Orn.bunting(c, 350, 2, 9, festiveFitr, n: 15, fw: 20, fh: 17);

      case SeasonalEvent.dhulHijjah:
        if (arafah) {
          Orn.sun(
            c,
            88,
            44,
            14,
            const Color(0xFFFFF3C4),
            rays: 16,
            rayColor: const Color(0xFFFFF3C4),
          );
          Orn.sparkle(c, 40, 90, 5, const Color(0xFFFFF3C4));
        } else {
          // Stars only over the sky side: the text column keeps its calm.
          Orn.starField(c, 130, 80, 9, 41, white, maxR: 1.2, spark: 0.1);
          Orn.sun(c, 86, 96, 14, const Color(0xFFFFD98A));
          Orn.crescent(c, 32, 30, 9, const Color(0xFFEFE7D0));
        }

      case SeasonalEvent.eidAdha:
        Orn.glow(
          c,
          const Offset(52, 62),
          50,
          const Color(0xFFFFD9A0),
          from: 0.45,
        );
        Orn.crescent(c, 52, 60, 21, const Color(0xFFFFE3B5));
        Orn.sparkle(c, 86, 46, 6, const Color(0xFFFFE3B5));
        Orn.tents(
          c,
          70,
          215,
          148,
          12,
          const Color(0xFFF6EBD2),
          const Color(0xFF5C2F1C),
          seed: 7,
          gap: 2.3,
        );
        Orn.palm(c, 24, 176, 70, const Color(0xFF1B0E07));
        Orn.bunting(c, 350, 2, 9, festiveAdha, n: 15, fw: 20, fh: 17);
    }
  }

  /// The four bunting colours of Eid al-Fitr: teal, gold, coral, lilac.
  static const List<Color> festiveFitr = [
    Color(0xFF2DD4BF),
    Color(0xFFF0B429),
    Color(0xFFFF8F7A),
    Color(0xFFB6A6F2),
  ];

  /// Earth-tone bunting for Eid al-Adha: brick, honey, olive, wool.
  static const List<Color> festiveAdha = [
    Color(0xFFC0643A),
    Color(0xFFE3A857),
    Color(0xFF6B7A33),
    Color(0xFFF6EBD2),
  ];

  /// The tint laid over the photograph: angle (CSS degrees), colours, stops.
  static BannerTint tint(
    SeasonalEvent event, {
    bool arafah = false,
    bool dark = false,
  }) {
    switch (event) {
      case SeasonalEvent.none:
        return const BannerTint(180, [Color(0x00000000)], [0]);
      case SeasonalEvent.ramadan:
        return BannerTint(
          155,
          dark
              // Lighter than the light mode's tint: the lantern photograph is
              // itself dark, and under a heavy indigo it vanished.
              ? const [Color(0xA308102A), Color(0x751E3670)]
              : const [Color(0xCC0E1A3A), Color(0x94243E78)],
          const [0, 1],
        );
      case SeasonalEvent.lastTenNights:
        return const BannerTint(
          170,
          [Color(0xB8040818), Color(0x6B1A2D62)],
          [0, 1],
        );
      case SeasonalEvent.eidFitr:
        return const BannerTint(
          150,
          [Color(0xE606453D), Color(0xC712917A)],
          [0, 1],
        );
      case SeasonalEvent.dhulHijjah:
        return arafah
            ? const BannerTint(
              190,
              [Color(0xDB14264A), Color(0x802F5286), Color(0x4DB58A52)],
              [0, 0.55, 1],
            )
            : const BannerTint(
              185,
              [Color(0xE01F3558), Color(0x853E5F8E), Color(0x47C98B52)],
              [0, 0.48, 1],
            );
      case SeasonalEvent.eidAdha:
        return BannerTint(
          185,
          [
            dark ? const Color(0xDB170E1F) : const Color(0xDB2A1B33),
            const Color(0x9E7A3A3A),
            const Color(0x73D48A4A),
          ],
          const [0, 0.55, 1],
        );
    }
  }

  /// How dark the scrim on the text side is, so white text stays readable.
  static double textScrim(SeasonalEvent event, {bool arafah = false}) {
    if (event == SeasonalEvent.dhulHijjah) {
      return arafah ? 0.50 : 0.54;
    }
    return 0.30;
  }

  /// A CSS-style linear gradient over [rect]: the angle as in `155deg`.
  static ui.Gradient cssGradient(
    Rect rect,
    double degrees,
    List<Color> colors,
    List<double> stops,
  ) {
    final a = degrees * math.pi / 180;
    final dx = math.sin(a);
    final dy = -math.cos(a);
    final length = (rect.width * dx).abs() + (rect.height * dy).abs();
    final center = rect.center;
    final half = Offset(dx, dy) * (length / 2);
    return ui.Gradient.linear(center - half, center + half, colors, stops);
  }
}

/// A tint over the photograph, as the mock-up wrote it.
class BannerTint {
  const BannerTint(this.degrees, this.colors, this.stops);

  final double degrees;
  final List<Color> colors;
  final List<double> stops;
}

/// Paints the tint, the cached ornaments and the text scrim over a photograph.
///
/// The ornaments are anchored to the end edge (the side away from the text) at
/// their design size, so a wide card gets more sky rather than stretched
/// lanterns. In a left-to-right layout everything — ornaments and scrim — is
/// mirrored, so the text always has its dark side behind it.
class SeasonalBannerPainter extends CustomPainter {
  SeasonalBannerPainter({
    required this.event,
    required this.arafah,
    required this.dark,
    required this.rtl,
  });

  final SeasonalEvent event;
  final bool arafah;
  final bool dark;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final tint = SeasonalBannerArt.tint(event, arafah: arafah, dark: dark);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = SeasonalBannerArt.cssGradient(
          rect,
          tint.degrees,
          tint.colors,
          tint.stops,
        ),
    );

    canvas.save();
    if (!rtl) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    // Ornaments hug the left edge of the design (the end edge in RTL).
    canvas.drawPicture(
      SeasonalBannerArt.picture(event, arafah: arafah, dark: dark),
    );

    final s = SeasonalBannerArt.textScrim(event, arafah: arafah);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(size.width, 0),
          Offset(0, 0),
          [
            Color.fromRGBO(0, 0, 0, s),
            Color.fromRGBO(0, 0, 0, s * 0.4),
            const Color(0x00000000),
          ],
          const [0, 0.55, 0.8],
        ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(SeasonalBannerPainter old) =>
      old.event != event ||
      old.arafah != arafah ||
      old.dark != dark ||
      old.rtl != rtl;
}
