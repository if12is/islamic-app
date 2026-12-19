import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// The drawn ornament set for the seasons: lanterns, crescents, stars, bunting,
/// dunes, tents, palms. Everything is a path — no images, ~0 bytes — and
/// everything draws in *design units* the caller scales into place.
///
/// The geometry is a port of the approved mock-ups' SVG library, so a banner
/// here lines up with the picture the owner signed off. These functions are
/// meant to be recorded once into a [ui.Picture] (see [OrnamentPicture]) and
/// replayed, never repainted shape by shape every frame.
///
/// Colours here are *illustration*, not interface: a lantern's brass or a
/// balloon's red does not follow the theme tokens, which is why this file sits
/// beside the other artwork on the colour-literal allowlist.
class Orn {
  Orn._();

  /// The mock-ups' seeded generator, so scatter lands where it did there.
  static double Function() rng(int seed) {
    var s = seed % 2147483647;
    if (s <= 0) {
      s += 2147483646;
    }
    return () {
      s = (s * 16807) % 2147483647;
      return s / 2147483647;
    };
  }

  static Paint _fill(Color color, [double opacity = 1]) =>
      Paint()
        ..style = PaintingStyle.fill
        ..isAntiAlias = true
        ..color = color.withValues(alpha: color.a * opacity);

  static Paint _stroke(Color color, double width, [double opacity = 1]) =>
      Paint()
        ..style = PaintingStyle.stroke
        ..isAntiAlias = true
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color.withValues(alpha: color.a * opacity);

  /// A soft round glow: a radial gradient, never a blur filter.
  static void glow(
    Canvas c,
    Offset center,
    double radius,
    Color color, {
    double from = 0.9,
    double to = 0,
  }) {
    final rect = Rect.fromCircle(center: center, radius: radius);
    c.drawCircle(
      center,
      radius,
      Paint()
        ..shader = ui.Gradient.radial(center, radius, [
          color.withValues(alpha: from),
          color.withValues(alpha: to),
        ]),
    );
    assert(rect.isFinite);
  }

  /// Four-point sparkle.
  static void sparkle(
    Canvas c,
    double cx,
    double cy,
    double r,
    Color color, [
    double opacity = 1,
  ]) {
    final k = r * 0.2;
    final p =
        Path()
          ..moveTo(cx, cy - r)
          ..quadraticBezierTo(cx + k, cy - k, cx + r, cy)
          ..quadraticBezierTo(cx + k, cy + k, cx, cy + r)
          ..quadraticBezierTo(cx - k, cy + k, cx - r, cy)
          ..quadraticBezierTo(cx - k, cy - k, cx, cy - r)
          ..close();
    c.drawPath(p, _fill(color, opacity));
  }

  static Path _square(double cx, double cy, double r, double angle) {
    final p = Path();
    for (var i = 0; i < 4; i++) {
      final t = angle + i * math.pi / 2;
      final x = cx + r * math.cos(t);
      final y = cy + r * math.sin(t);
      if (i == 0) {
        p.moveTo(x, y);
      } else {
        p.lineTo(x, y);
      }
    }
    return p..close();
  }

  /// Eight-pointed khatam: two squares.
  static void star8(
    Canvas c,
    double cx,
    double cy,
    double r,
    Color? fill, {
    Color? stroke,
    double strokeWidth = 1,
    double opacity = 1,
    double rotation = 0,
  }) {
    final a0 = rotation * math.pi / 180;
    final a = _square(cx, cy, r, a0 + math.pi / 4);
    final b = _square(cx, cy, r, a0);
    if (fill != null) {
      c.drawPath(Path.combine(PathOperation.union, a, b), _fill(fill, opacity));
    }
    if (stroke != null) {
      c
        ..drawPath(a, _stroke(stroke, strokeWidth, opacity))
        ..drawPath(b, _stroke(stroke, strokeWidth, opacity));
    }
  }

  /// Five-pointed star.
  static void star5(
    Canvas c,
    double cx,
    double cy,
    double r,
    Color color, [
    double opacity = 1,
  ]) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final rr = i.isOdd ? r * 0.4 : r;
      final t = -math.pi / 2 + i * math.pi / 5;
      final x = cx + rr * math.cos(t);
      final y = cy + rr * math.sin(t);
      if (i == 0) {
        p.moveTo(x, y);
      } else {
        p.lineTo(x, y);
      }
    }
    c.drawPath(p..close(), _fill(color, opacity));
  }

  /// A crescent: a disc with a second disc taken out of it.
  static void crescent(
    Canvas c,
    double cx,
    double cy,
    double r,
    Color color, {
    double cut = 0.82,
    double dx = 0.34,
    double dy = -0.12,
    double opacity = 1,
    Color? glowColor,
  }) {
    if (glowColor != null) {
      glow(c, Offset(cx, cy), r * 1.9, glowColor, from: 0.5);
    }
    final disc =
        Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r));
    final bite =
        Path()..addOval(
          Rect.fromCircle(
            center: Offset(cx + r * dx, cy + r * dy),
            radius: r * cut,
          ),
        );
    c.drawPath(
      Path.combine(PathOperation.difference, disc, bite),
      _fill(color, opacity),
    );
  }

  /// A scatter of stars and sparkles.
  static void starField(
    Canvas c,
    double w,
    double h,
    int n,
    int seed,
    Color color, {
    double maxR = 1.6,
    double minY = 0,
    double? maxY,
    double spark = 0.15,
    double op = 0.9,
  }) {
    final r = rng(seed);
    for (var i = 0; i < n; i++) {
      final x = r() * w;
      final y = minY + r() * ((maxY ?? h) - minY);
      final rr = 0.5 + r() * maxR;
      if (r() < spark) {
        sparkle(c, x, y, rr * 3.2, color, 0.55 + r() * 0.4);
      } else {
        c.drawCircle(Offset(x, y), rr, _fill(color, 0.25 + r() * op * 0.75));
      }
    }
  }

  /// A fanous. The attach point is the origin; the caller translates/rotates.
  /// [kind]: 'a' square, 'b' star (abu negma), 'c' round.
  static void lantern(
    Canvas c, {
    String kind = 'a',
    double s = 1,
    double drop = 28,
    Color color = const Color(0xFFF2B33D),
    Color glass = const Color(0xFFFFD98A),
    Color dark = const Color(0xFF1A1A2E),
    bool glowOn = true,
  }) {
    final w = 26 * s;
    final h = 40 * s;
    final top = drop;
    final bodyBox = Rect.fromLTWH(-w * 0.5, top, w, h);

    Paint glassPaint(Rect box) =>
        Paint()
          ..isAntiAlias = true
          ..shader = ui.Gradient.radial(
            box.center,
            box.shortestSide * 0.6 + box.longestSide * 0.0,
            [const Color(0xFFFFF6D6), glass, color.withValues(alpha: 0.85)],
            [0, 0.45, 1],
          );

    if (glowOn) {
      glow(c, Offset(0, top + h * 0.52), h * 0.95, color, from: 0.42);
    }
    c
      ..drawLine(Offset.zero, Offset(0, top), _stroke(color, 1.1, 0.75))
      ..drawCircle(Offset(0, top - 1), 2.2 * s, _fill(color));

    if (kind == 'a') {
      c.drawPath(
        Path()
          ..moveTo(-w * 0.2, top)
          ..lineTo(w * 0.2, top)
          ..lineTo(w * 0.5, top + h * 0.2)
          ..lineTo(-w * 0.5, top + h * 0.2)
          ..close(),
        _fill(color),
      );
      final glassRect = Rect.fromLTRB(
        -w * 0.5,
        top + h * 0.2,
        w * 0.5,
        top + h * 0.8,
      );
      c
        ..drawRect(glassRect, glassPaint(glassRect))
        ..drawRect(glassRect, _stroke(color, 1.4 * s))
        ..drawPath(
          Path()
            ..moveTo(-w * 0.5, top + h * 0.8)
            ..lineTo(w * 0.5, top + h * 0.8)
            ..lineTo(w * 0.32, top + h)
            ..lineTo(-w * 0.32, top + h)
            ..close(),
          _fill(color),
        )
        ..drawPath(
          Path()
            ..moveTo(-w * 0.17, top + h * 0.78)
            ..lineTo(-w * 0.17, top + h * 0.38)
            ..quadraticBezierTo(0, top + h * 0.26, w * 0.17, top + h * 0.38)
            ..lineTo(w * 0.17, top + h * 0.78)
            ..close(),
          _fill(dark, 0.32),
        )
        ..drawPath(
          Path()
            ..moveTo(-w * 0.5, top + h * 0.5)
            ..lineTo(w * 0.5, top + h * 0.5)
            ..moveTo(0, top + h * 0.2)
            ..lineTo(0, top + h * 0.8),
          _stroke(color, s, 0.8),
        );
    } else if (kind == 'b') {
      final cy = top + h * 0.5;
      final rr = h * 0.5;
      final hex = Path();
      for (var i = 0; i < 6; i++) {
        final t = -math.pi / 2 + i * math.pi / 3;
        final x = rr * 0.82 * math.cos(t);
        final y = cy + rr * math.sin(t);
        if (i == 0) {
          hex.moveTo(x, y);
        } else {
          hex.lineTo(x, y);
        }
      }
      hex.close();
      c
        ..drawPath(
          Path()
            ..moveTo(-w * 0.18, top - 2 * s)
            ..lineTo(w * 0.18, top - 2 * s)
            ..lineTo(w * 0.3, top + 2 * s)
            ..lineTo(-w * 0.3, top + 2 * s)
            ..close(),
          _fill(color),
        )
        ..drawPath(hex, glassPaint(hex.getBounds()))
        ..drawPath(hex, _stroke(color, 1.5 * s));
      star8(c, 0, cy, rr * 0.52, color, opacity: 0.85);
      c
        ..drawCircle(Offset(0, cy), rr * 0.16, _fill(glass))
        ..drawPath(
          Path()
            ..moveTo(-w * 0.2, cy + rr)
            ..lineTo(w * 0.2, cy + rr)
            ..lineTo(w * 0.1, cy + rr + 6 * s)
            ..lineTo(-w * 0.1, cy + rr + 6 * s)
            ..close(),
          _fill(color),
        );
    } else {
      final cy = top + h * 0.56;
      final rx = w * 0.56;
      final ry = h * 0.4;
      final oval = Rect.fromCenter(
        center: Offset(0, cy),
        width: rx * 2,
        height: ry * 2,
      );
      c
        ..drawPath(
          Path()
            ..moveTo(-w * 0.14, top)
            ..lineTo(w * 0.14, top)
            ..lineTo(w * 0.3, top + h * 0.18)
            ..lineTo(-w * 0.3, top + h * 0.18)
            ..close(),
          _fill(color),
        )
        ..drawOval(oval, glassPaint(oval))
        ..drawOval(oval, _stroke(color, 1.5 * s))
        ..drawPath(
          Path()
            ..moveTo(0, cy - ry)
            ..lineTo(0, cy + ry)
            ..moveTo(-rx * 0.62, cy - ry * 0.72)
            ..quadraticBezierTo(-rx * 0.5, cy, -rx * 0.62, cy + ry * 0.72)
            ..moveTo(rx * 0.62, cy - ry * 0.72)
            ..quadraticBezierTo(rx * 0.5, cy, rx * 0.62, cy + ry * 0.72),
          _stroke(color, s, 0.85),
        )
        ..drawPath(
          Path()
            ..moveTo(-w * 0.2, cy + ry)
            ..lineTo(w * 0.2, cy + ry)
            ..lineTo(w * 0.08, cy + ry + 7 * s)
            ..lineTo(-w * 0.08, cy + ry + 7 * s)
            ..close(),
          _fill(color),
        );
    }
    assert(bodyBox.isFinite);
  }

  static Offset _curve(double w, double ya, double yb, double sag, double t) =>
      Offset(w * t, (1 - t) * ya + t * yb + 4 * sag * t * (1 - t));

  /// Flags on a sagging wire.
  static void bunting(
    Canvas c,
    double w,
    double y0,
    double sag,
    List<Color> colors, {
    int n = 11,
    double fw = 22,
    double fh = 26,
    double op = 1,
    Color? wire = const Color(0x8CFFFFFF),
    double? y1,
  }) {
    final ya = y0;
    final yb = y1 ?? y0;
    if (wire != null) {
      c.drawPath(
        Path()
          ..moveTo(0, ya)
          ..quadraticBezierTo(w / 2, ya + sag * 2, w, yb),
        _stroke(wire, 1.2),
      );
    }
    for (var i = 0; i < n; i++) {
      final t = (i + 0.5) / n;
      final p = _curve(w, ya, yb, sag, t);
      final a = _curve(w, ya, yb, sag, math.max(0, t - 0.001));
      final b = _curve(w, ya, yb, sag, math.min(1, t + 0.001));
      final angle = math.atan2(b.dy - a.dy, b.dx - a.dx);
      c
        ..save()
        ..translate(p.dx, p.dy)
        ..rotate(angle)
        ..drawPath(
          Path()
            ..moveTo(-fw / 2, 0)
            ..lineTo(fw / 2, 0)
            ..lineTo(0, fh)
            ..close(),
          _fill(colors[i % colors.length], op),
        )
        ..drawPath(
          Path()
            ..moveTo(-fw / 2 + 4, 3)
            ..lineTo(fw / 2 - 4, 3)
            ..lineTo(0, fh - 6)
            ..close(),
          _stroke(const Color(0xFFFFFFFF), 0.8, 0.35),
        )
        ..restore();
    }
  }

  /// Confetti: slips, dots and sparkles.
  static void confetti(
    Canvas c,
    double w,
    double h,
    int n,
    int seed,
    List<Color> colors, {
    double minY = 0,
    double? maxY,
    double size = 5,
  }) {
    final r = rng(seed);
    for (var i = 0; i < n; i++) {
      final x = r() * w;
      final y = minY + r() * ((maxY ?? h) - minY);
      final a = r() * 360;
      final color = colors[i % colors.length];
      switch (i % 3) {
        case 0:
          c
            ..save()
            ..translate(x, y)
            ..rotate(a * math.pi / 180)
            ..drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(0, 0, size, size * 0.45),
                const Radius.circular(1),
              ),
              _fill(color),
            )
            ..restore();
        case 1:
          c.drawCircle(Offset(x, y), size * 0.35, _fill(color));
        default:
          sparkle(c, x, y, size * 0.8, color);
      }
    }
  }

  /// The khayamiya appliqué band: lozenges and a dot between double rules.
  static void khayamiya(Canvas c, double w, double h, {double rounded = 0}) {
    const cream = Color(0xFFF6EBD2);
    const c1 = Color(0xFF1F3A6E);
    const c2 = Color(0xFF1E7A5A);
    const c3 = Color(0xFFB23A2E);
    const c4 = Color(0xFFE0A526);
    final cw = h * 1.5;
    c
      ..save()
      ..clipRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, w, h),
          Radius.circular(rounded),
        ),
      )
      ..drawRect(Rect.fromLTWH(0, 0, w, h), _fill(cream));
    for (var x = 0.0; x < w; x += cw) {
      c
        ..drawPath(
          Path()
            ..moveTo(x + cw / 2, h * 0.16)
            ..lineTo(x + cw * 0.86, h / 2)
            ..lineTo(x + cw / 2, h * 0.84)
            ..lineTo(x + cw * 0.14, h / 2)
            ..close(),
          _fill(c1),
        )
        ..drawPath(
          Path()
            ..moveTo(x + cw / 2, h * 0.3)
            ..lineTo(x + cw * 0.7, h / 2)
            ..lineTo(x + cw / 2, h * 0.7)
            ..lineTo(x + cw * 0.3, h / 2)
            ..close(),
          _fill(c3),
        )
        ..drawCircle(Offset(x + cw / 2, h / 2), h * 0.09, _fill(c4))
        ..drawPath(
          Path()
            ..moveTo(x, h / 2)
            ..relativeLineTo(cw * 0.1, 0)
            ..moveTo(x + cw * 0.9, h / 2)
            ..relativeLineTo(cw * 0.1, 0),
          _stroke(c2, h * 0.12)..strokeCap = StrokeCap.butt,
        );
    }
    c
      ..drawRect(Rect.fromLTWH(0, 0, w, h * 0.1), _fill(c1))
      ..drawRect(Rect.fromLTWH(0, h * 0.9, w, h * 0.1), _fill(c1))
      ..drawRect(Rect.fromLTWH(0, h * 0.1, w, h * 0.05), _fill(c4))
      ..drawRect(Rect.fromLTWH(0, h * 0.85, w, h * 0.05), _fill(c4))
      ..restore();
  }

  /// A one-colour geometric border: tiny diamonds and dashes.
  static void geoBorder(
    Canvas c,
    double w,
    Color color, {
    double op = 0.5,
    double h = 8,
  }) {
    final stroke = _stroke(color, 1, op)..strokeCap = StrokeCap.butt;
    for (var x = 0.0; x < w; x += h * 2) {
      c
        ..drawPath(
          Path()
            ..moveTo(x + h, h * 0.12)
            ..lineTo(x + h * 1.55, h / 2)
            ..lineTo(x + h, h * 0.88)
            ..lineTo(x + h * 0.45, h / 2)
            ..close(),
          stroke,
        )
        ..drawCircle(Offset(x + h, h / 2), 1, _fill(color, op))
        ..drawPath(
          Path()
            ..moveTo(x, h / 2)
            ..relativeLineTo(h * 0.3, 0)
            ..moveTo(x + h * 1.7, h / 2)
            ..relativeLineTo(h * 0.3, 0),
          stroke,
        );
    }
  }

  /// Rolling dunes, one filled layer each.
  static void dunes(Canvas c, double w, double h, List<DuneLayer> layers) {
    for (final layer in layers) {
      final k = layer.k;
      final path =
          Path()
            ..moveTo(0, h)
            ..lineTo(0, layer.y);
      for (var x = 0.0; x <= w; x += 10) {
        path.lineTo(
          x,
          layer.y +
              math.sin(x * k + layer.phase) * layer.amp +
              math.sin(x * k * 2.3 + layer.phase * 1.7) * layer.amp * 0.35,
        );
      }
      c.drawPath(
        path
          ..lineTo(w, h)
          ..close(),
        _fill(layer.color),
      );
    }
  }

  /// Rows of abstract tents: triangles with a door.
  static void tents(
    Canvas c,
    double x0,
    double x1,
    double y,
    double size,
    Color fill,
    Color door, {
    int seed = 5,
    int rows = 1,
    double gap = 1.35,
  }) {
    final r = rng(seed);
    for (var row = 0; row < rows; row++) {
      final sz = size * (1 - row * 0.28);
      final yy = y - row * size * 0.34;
      for (var x = x0 + (row % 2) * sz * 0.6; x < x1; x += sz * gap) {
        final jitter = (r() - 0.5) * 3;
        c
          ..save()
          ..translate(x + jitter, yy)
          ..drawPath(
            Path()
              ..moveTo(-sz * 0.55, 0)
              ..lineTo(0, -sz * 0.85)
              ..lineTo(sz * 0.55, 0)
              ..close(),
            _fill(fill),
          )
          ..drawPath(
            Path()
              ..moveTo(-sz * 0.1, 0)
              ..lineTo(-sz * 0.1, -sz * 0.26)
              ..quadraticBezierTo(0, -sz * 0.34, sz * 0.1, -sz * 0.26)
              ..lineTo(sz * 0.1, 0)
              ..close(),
            _fill(door),
          )
          ..drawLine(
            Offset(0, -sz * 0.85),
            Offset(0, -sz * 0.98),
            _stroke(fill, 1.2),
          )
          ..restore();
      }
    }
  }

  /// A palm: a leaning trunk and seven fronds.
  static void palm(
    Canvas c,
    double x,
    double y,
    double h,
    Color color, {
    double flip = 1,
    double lean = 0.08,
  }) {
    c.drawPath(
      Path()
        ..moveTo(x, y)
        ..quadraticBezierTo(
          x + flip * h * lean * 4,
          y - h * 0.5,
          x + flip * h * lean * 3,
          y - h,
        ),
      _stroke(color, h * 0.045),
    );
    final tx = x + flip * h * lean * 3;
    final ty = y - h;
    for (final a in const [-160, -125, -90, -55, -20, 15, 195]) {
      final r = a * math.pi / 180;
      final len = h * 0.46;
      c.drawPath(
        Path()
          ..moveTo(tx, ty)
          ..quadraticBezierTo(
            tx + math.cos(r) * len * 0.55,
            ty + math.sin(r) * len * 0.8 - len * 0.2,
            tx + math.cos(r) * len,
            ty + math.sin(r) * len * 0.8 + len * 0.28,
          ),
        _stroke(color, h * 0.03),
      );
    }
  }

  /// The sun: a glow, optional rays, a disc.
  static void sun(
    Canvas c,
    double cx,
    double cy,
    double r,
    Color color, {
    int rays = 0,
    Color? rayColor,
  }) {
    glow(c, Offset(cx, cy), r * 3.2, color, from: 0.75);
    for (var i = 0; i < rays; i++) {
      final a = i * 2 * math.pi / rays;
      c.drawLine(
        Offset(cx + math.cos(a) * r * 1.35, cy + math.sin(a) * r * 1.35),
        Offset(cx + math.cos(a) * r * 2.1, cy + math.sin(a) * r * 2.1),
        _stroke(rayColor ?? color, 1.4, 0.6),
      );
    }
    c.drawCircle(Offset(cx, cy), r, _fill(color));
  }

  static void balloon(Canvas c, double x, double y, double r, Color color) {
    c
      ..drawPath(
        Path()
          ..moveTo(x, y + r * 1.25)
          ..relativeQuadraticBezierTo(r * 0.25, r * 0.8, -r * 0.1, r * 1.6),
        _stroke(const Color(0xFFFFFFFF), 1, 0.6),
      )
      ..drawOval(
        Rect.fromCenter(center: Offset(x, y), width: r * 2, height: r * 2.4),
        _fill(color),
      )
      ..drawPath(
        Path()
          ..moveTo(x - r * 0.12, y + r * 1.2)
          ..lineTo(x + r * 0.12, y + r * 1.2)
          ..lineTo(x, y + r * 1.02)
          ..close(),
        _fill(color),
      )
      ..save()
      ..translate(x - r * 0.38, y - r * 0.45)
      ..rotate(25 * math.pi / 180)
      ..drawOval(
        Rect.fromCenter(center: Offset.zero, width: r * 0.32, height: r * 0.6),
        _fill(const Color(0xFFFFFFFF), 0.55),
      )
      ..restore();
  }

  /// A date fruit trio, for the iftar icon.
  static void dates(Canvas c, double x, double y, double s0) {
    const body = Color(0xFF7A4A22);
    const hi = Color(0xFFC58A55);
    for (final (dx, dy, a) in const [
      (-0.6, 0.0, -25.0),
      (0.6, 0.1, 22.0),
      (0.0, -0.4, 4.0),
    ]) {
      c
        ..save()
        ..translate(x + dx * s0, y + dy * s0)
        ..rotate(a * math.pi / 180)
        ..drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: s0 * 0.84,
            height: s0 * 1.4,
          ),
          _fill(body),
        )
        ..drawOval(
          Rect.fromCenter(
            center: Offset(-s0 * 0.12, -s0 * 0.22),
            width: s0 * 0.14,
            height: s0 * 0.6,
          ),
          _fill(hi, 0.7),
        )
        ..restore();
    }
  }

  /// A plain sheep icon — wool, a dark head, four legs, no face.
  static void sheep(
    Canvas c,
    double x,
    double y,
    double s0, {
    Color wool = const Color(0xFFF6EFE0),
    Color head = const Color(0xFF3C2D22),
  }) {
    for (final (dx, dy, r) in const [
      (-0.55, 0.0, 0.42),
      (-0.15, -0.2, 0.5),
      (0.3, -0.1, 0.48),
      (0.62, 0.05, 0.38),
      (0.0, 0.2, 0.45),
      (-0.4, 0.25, 0.36),
      (0.4, 0.25, 0.36),
    ]) {
      c.drawCircle(Offset(x + dx * s0, y + dy * s0), r * s0, _fill(wool));
    }
    c
      ..drawOval(
        Rect.fromCenter(
          center: Offset(x - s0 * 1.05, y + s0 * 0.05),
          width: s0 * 0.6,
          height: s0 * 0.72,
        ),
        _fill(head),
      )
      ..drawCircle(
        Offset(x - s0 * 1.12, y - s0 * 0.04),
        s0 * 0.04,
        _fill(wool),
      );
    for (final dx in const [-0.45, -0.1, 0.35, 0.6]) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            x + dx * s0 - s0 * 0.05,
            y + s0 * 0.55,
            s0 * 0.1,
            s0 * 0.42,
          ),
          Radius.circular(s0 * 0.04),
        ),
        _fill(head),
      );
    }
  }

  /// A geometric rosette, drawn as faint strokes.
  static void rosette(
    Canvas c,
    double cx,
    double cy,
    double r,
    Color color, {
    double sw = 1,
    double op = 0.5,
    int petals = 8,
  }) {
    final paint = _stroke(color, sw, op);
    for (var i = 0; i < petals; i++) {
      c
        ..save()
        ..translate(cx, cy)
        ..rotate(i * 2 * math.pi / petals)
        ..drawOval(
          Rect.fromCenter(
            center: Offset(0, -r * 0.5),
            width: r * 0.52,
            height: r,
          ),
          paint,
        )
        ..restore();
    }
    c
      ..drawCircle(Offset(cx, cy), r, paint)
      ..drawCircle(Offset(cx, cy), r * 0.5, paint);
    star8(
      c,
      cx,
      cy,
      r * 0.5,
      null,
      stroke: color,
      strokeWidth: sw,
      opacity: op,
    );
  }

  /// A string of warm lights.
  static void fairyLights(
    Canvas c,
    double w,
    double y0,
    double sag,
    List<Color> colors, {
    int n = 12,
    double glowR = 7,
    double? y1,
  }) {
    final ya = y0;
    final yb = y1 ?? y0;
    c.drawPath(
      Path()
        ..moveTo(0, ya)
        ..quadraticBezierTo(w / 2, ya + sag * 2, w, yb),
      _stroke(const Color(0xFFFFEBBE), 1, 0.4),
    );
    for (var i = 0; i < n; i++) {
      final t = (i + 0.5) / n;
      final p = _curve(w, ya, yb, sag, t);
      final color = colors[i % colors.length];
      glow(c, Offset(p.dx, p.dy + 4), glowR, color, from: 0.8);
      c.drawCircle(Offset(p.dx, p.dy + 4), 2.1, _fill(color));
    }
  }
}

/// One layer of dunes.
class DuneLayer {
  const DuneLayer({
    required this.y,
    required this.amp,
    required this.color,
    this.phase = 0,
    this.k = 0.012,
  });

  final double y;
  final double amp;
  final Color color;
  final double phase;
  final double k;
}

/// Records artwork once and replays it, so a banner or a decoration strip costs
/// one `drawPicture` per frame instead of a few hundred shapes.
class OrnamentPicture {
  OrnamentPicture._();

  static ui.Picture record(Size size, void Function(Canvas canvas) draw) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Offset.zero & size);
    draw(canvas);
    return recorder.endRecording();
  }
}
