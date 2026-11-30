import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../providers/reader_settings_provider.dart';

/// Original vector ornament in the spirit of the printed Madinah Mushaf: the
/// banner each surah opens with, the illuminated frame round the page it opens
/// on, and the rosette that closes every verse.
///
/// Nothing here is traced or scanned. It is generated geometry — eight-pointed
/// stars, scalloped rings, petals, a woven strip — drawn from one small set of
/// helpers, so it is sharp at any size, costs no asset, and takes every colour
/// from the reader's [OrnamentPalette]: change the page colour and the
/// ornament changes with it.
///
/// The ornaments sit at the edges of the page and above the text, never behind
/// it. The reading surface stays as quiet as it was.

// ---------------------------------------------------------------- geometry

/// A star with [points] tips, between an outer and an inner radius.
Path _starPath(Offset c, double outer, double inner, int points) {
  final path = Path();
  for (var i = 0; i < points * 2; i++) {
    final radius = i.isEven ? outer : inner;
    final angle = -math.pi / 2 + i * math.pi / points;
    final p = c + Offset(math.cos(angle), math.sin(angle)) * radius;
    if (i == 0) {
      path.moveTo(p.dx, p.dy);
    } else {
      path.lineTo(p.dx, p.dy);
    }
  }
  return path..close();
}

/// A circle edged with [bumps] shallow arcs, like the scalloped rim of a
/// Mushaf medallion.
Path _scallopPath(Offset c, double radius, int bumps, {double depth = 0.1}) {
  final path = Path();
  final step = 2 * math.pi / bumps;
  for (var i = 0; i < bumps; i++) {
    final a0 = -math.pi / 2 + i * step;
    final a1 = a0 + step;
    final p0 = c + Offset(math.cos(a0), math.sin(a0)) * radius;
    final p1 = c + Offset(math.cos(a1), math.sin(a1)) * radius;
    if (i == 0) {
      path.moveTo(p0.dx, p0.dy);
    }
    final mid = (a0 + a1) / 2;
    final ctrl =
        c + Offset(math.cos(mid), math.sin(mid)) * radius * (1 + depth * 2);
    path.quadraticBezierTo(ctrl.dx, ctrl.dy, p1.dx, p1.dy);
  }
  return path..close();
}

/// Eight petals round a core, alternating the two flower colours.
void _rosette(
  Canvas canvas,
  Offset c,
  double r,
  OrnamentPalette p, {
  int petals = 8,
  bool outline = true,
}) {
  final fill = Paint()..style = PaintingStyle.fill;
  final stroke =
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.6, r * 0.06)
        ..color = p.line.withValues(alpha: 0.9);
  final petalLength = r;
  final petalWidth = r * 0.52;
  for (var i = 0; i < petals; i++) {
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(i * 2 * math.pi / petals);
    final rect = Rect.fromCenter(
      center: Offset(0, -petalLength * 0.56),
      width: petalWidth,
      height: petalLength * 0.9,
    );
    fill.color = (i.isEven ? p.petalA : p.petalB).withValues(alpha: 0.92);
    canvas.drawOval(rect, fill);
    if (outline) {
      canvas.drawOval(rect, stroke);
    }
    canvas.restore();
  }
  canvas
    ..drawCircle(c, r * 0.3, fill..color = p.core)
    ..drawCircle(c, r * 0.3, stroke);
}

/// The khatam: an eight-pointed star drawn as two interlocking squares.
void _khatam(Canvas canvas, Offset c, double r, Paint paint) {
  for (final turn in const [0.0, math.pi / 4]) {
    final path = Path();
    for (var i = 0; i < 4; i++) {
      final a = turn + math.pi / 4 + i * math.pi / 2;
      final point = c + Offset(math.cos(a), math.sin(a)) * r;
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    canvas.drawPath(path..close(), paint);
  }
}

/// Two waves crossing, the way a printed border weaves.
void _weave(Canvas canvas, Rect rect, Paint a, Paint b, {double period = 18}) {
  final path1 = Path();
  final path2 = Path();
  final amp = rect.height / 2 - 1;
  final cy = rect.center.dy;
  var first = true;
  for (var x = 0.0; x <= rect.width; x += 1.5) {
    final t = x / period * 2 * math.pi;
    final y1 = cy + math.sin(t) * amp;
    final y2 = cy - math.sin(t) * amp;
    if (first) {
      path1.moveTo(rect.left + x, y1);
      path2.moveTo(rect.left + x, y2);
      first = false;
    } else {
      path1.lineTo(rect.left + x, y1);
      path2.lineTo(rect.left + x, y2);
    }
  }
  canvas
    ..drawPath(path1, a)
    ..drawPath(path2, b);
}

Paint _line(Color color, double width) =>
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = color;

// ----------------------------------------------------------------- banner

/// The surah banner: a long cartouche with a scalloped medallion at each end,
/// a woven field between them, and a calm plaque in the middle for the name.
class MushafBannerPainter extends CustomPainter {
  const MushafBannerPainter({required this.palette});

  final OrnamentPalette palette;

  /// How wide the name plaque is, as a fraction of the space between the
  /// medallions. The widget lays the lettering out over exactly this.
  static const double plaqueFraction = 0.58;

  /// The radius of an end medallion for a banner of this [height].
  static double endRadius(double height) => height * 0.44;

  @override
  void paint(Canvas canvas, Size size) {
    final p = palette;
    final h = size.height;
    final w = size.width;
    final cy = h / 2;
    final endR = endRadius(h);
    if (w < endR * 4) {
      return;
    }

    // The bar between the medallions.
    final barTop = h * 0.2;
    final barBottom = h * 0.8;
    final bar = RRect.fromLTRBR(
      endR * 0.9,
      barTop,
      w - endR * 0.9,
      barBottom,
      Radius.circular(h * 0.06),
    );
    canvas
      ..drawRRect(bar, Paint()..color = p.band)
      ..drawRRect(bar, _line(p.line, 1.4))
      ..drawRRect(bar.deflate(2.6), _line(p.gold, 0.8));

    final inner = bar.deflate(4);

    // The name plaque, with pointed ends, as tall as the bar allows so the
    // lettering has room.
    final span = bar.width;
    final plaqueW = span * plaqueFraction;
    final plaqueRect = Rect.fromCenter(
      center: Offset(w / 2, cy),
      width: plaqueW,
      height: inner.height,
    );
    final point = plaqueRect.height * 0.3;
    final plaque =
        Path()
          ..moveTo(plaqueRect.left, plaqueRect.center.dy)
          ..lineTo(plaqueRect.left + point, plaqueRect.top)
          ..lineTo(plaqueRect.right - point, plaqueRect.top)
          ..lineTo(plaqueRect.right, plaqueRect.center.dy)
          ..lineTo(plaqueRect.right - point, plaqueRect.bottom)
          ..lineTo(plaqueRect.left + point, plaqueRect.bottom)
          ..close();
    canvas
      ..drawPath(plaque, Paint()..color = p.plaque)
      ..drawPath(plaque, _line(p.gold, 1.1));

    // The woven strips run along the edges of the two fields either side of
    // the plaque.
    final weave1 = _line(p.line.withValues(alpha: 0.75), 0.9);
    final weave2 = _line(p.gold.withValues(alpha: 0.95), 0.9);
    const strip = 6.0;
    final fieldLeft = Rect.fromLTRB(
      inner.left,
      inner.top,
      plaqueRect.left + point - 2,
      inner.bottom,
    );
    final fieldRight = Rect.fromLTRB(
      plaqueRect.right - point + 2,
      inner.top,
      inner.right,
      inner.bottom,
    );
    for (final field in [fieldLeft, fieldRight]) {
      if (field.width <= 12) {
        continue;
      }
      _weave(
        canvas,
        Rect.fromLTWH(field.left, field.top, field.width, strip),
        weave1,
        weave2,
        period: 14,
      );
      _weave(
        canvas,
        Rect.fromLTWH(field.left, field.bottom - strip, field.width, strip),
        weave1,
        weave2,
        period: 14,
      );
    }

    // Stars and flowers fill the field on either side of the plaque.
    final fieldWidth = (span - plaqueW) / 2 - point * 0.5;
    if (fieldWidth > 14) {
      final unit = math.min(fieldWidth / 1.4, inner.height * 0.3);
      final starPaint = _line(p.line, 0.9);
      for (final side in const [-1.0, 1.0]) {
        final start =
            w / 2 + side * (plaqueW / 2 + point * 0.5 + fieldWidth / 2);
        final c = Offset(start, cy);
        _khatam(canvas, c, unit * 0.78, starPaint);
        _rosette(canvas, c, unit * 0.5, p, outline: false);
      }
    }

    // The scalloped medallions at the ends.
    for (final x in [endR, w - endR]) {
      _medallion(canvas, Offset(x, cy), endR, p);
    }
  }

  void _medallion(Canvas canvas, Offset c, double r, OrnamentPalette p) {
    final scallop = _scallopPath(c, r * 0.9, 16, depth: 0.045);
    canvas
      ..drawPath(scallop, Paint()..color = p.band)
      ..drawPath(scallop, _line(p.line, 1.4))
      ..drawCircle(
        c,
        r * 0.72,
        Paint()..color = p.plaque.withValues(alpha: 0.95),
      )
      ..drawCircle(c, r * 0.72, _line(p.gold, 1))
      ..drawCircle(c, r * 0.66, _line(p.line.withValues(alpha: 0.6), 0.6));
    _khatam(canvas, c, r * 0.62, _line(p.line, 0.9));
    final star = _starPath(c, r * 0.5, r * 0.28, 8);
    canvas.drawPath(star, Paint()..color = p.band);
    canvas.drawPath(star, _line(p.gold, 0.7));
    _rosette(canvas, c, r * 0.36, p);
  }

  @override
  bool shouldRepaint(covariant MushafBannerPainter old) =>
      old.palette != palette;
}

/// The banner with the surah's name laid over its plaque.
class SurahBanner extends StatelessWidget {
  const SurahBanner({
    super.key,
    required this.palette,
    required this.name,
    required this.subtitle,
    required this.nameStyle,
    required this.subtitleStyle,
    this.height = 90,
  });

  final OrnamentPalette palette;
  final String name;
  final String subtitle;
  final TextStyle nameStyle;
  final TextStyle subtitleStyle;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final endR = MushafBannerPainter.endRadius(height);
          final span = math.max(0.0, constraints.maxWidth - endR * 2);
          final plaque = span * MushafBannerPainter.plaqueFraction;
          return CustomPaint(
            painter: MushafBannerPainter(palette: palette),
            child: Center(
              child: SizedBox(
                width: math.max(0, plaque - height * 0.4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        style: nameStyle,
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        style: subtitleStyle,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ------------------------------------------------------------------ frame

/// The illuminated border of a surah's opening page: two rules with a woven
/// band of stars between them, a flower in each corner and a medallion down
/// each side.
class MushafFramePainter extends CustomPainter {
  const MushafFramePainter({required this.palette, this.thickness = 16});

  final OrnamentPalette palette;
  final double thickness;

  @override
  void paint(Canvas canvas, Size size) {
    final p = palette;
    final t = thickness;
    final w = size.width;
    final h = size.height;
    if (w < t * 6 || h < t * 6) {
      return;
    }

    final outer = RRect.fromLTRBR(
      1.5,
      1.5,
      w - 1.5,
      h - 1.5,
      Radius.circular(t * 1.1),
    );
    final inner = outer.deflate(t);

    // The band.
    final band =
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRRect(outer)
          ..addRRect(inner);
    canvas
      ..drawPath(band, Paint()..color = p.band)
      ..drawRRect(outer, _line(p.line, 1.5))
      ..drawRRect(outer.deflate(2.8), _line(p.gold, 0.8))
      ..drawRRect(inner, _line(p.line, 1.1))
      ..drawRRect(inner.inflate(-2.2), _line(p.gold, 0.6));

    // A star in a square every so often, drawn from one path moved about.
    final cell = t * 1.25;
    final starPaint = _line(p.line.withValues(alpha: 0.85), 0.8);
    final dot = Paint()..color = p.gold;
    final mid = t / 2 + 1.5;

    void unitAt(Offset c, int index) {
      if (index.isEven) {
        _khatam(canvas, c, t * 0.26, starPaint);
        canvas.drawCircle(c, t * 0.06, dot);
      } else {
        final d = t * 0.2;
        final diamond =
            Path()
              ..moveTo(c.dx, c.dy - d)
              ..lineTo(c.dx + d, c.dy)
              ..lineTo(c.dx, c.dy + d)
              ..lineTo(c.dx - d, c.dy)
              ..close();
        canvas.drawPath(
          diamond,
          Paint()..color = p.petalA.withValues(alpha: 0.85),
        );
        canvas.drawPath(diamond, starPaint);
      }
    }

    final across = ((w - t * 3.4) / cell).floor();
    final xStart = (w - (across - 1) * cell) / 2;
    for (var i = 0; i < across; i++) {
      unitAt(Offset(xStart + i * cell, mid), i);
      unitAt(Offset(xStart + i * cell, h - mid), i);
    }
    final down = ((h - t * 3.4) / cell).floor();
    final yStart = (h - (down - 1) * cell) / 2;
    for (var i = 0; i < down; i++) {
      unitAt(Offset(mid, yStart + i * cell), i);
      unitAt(Offset(w - mid, yStart + i * cell), i);
    }

    // A medallion down each side, spaced a screen or so apart.
    final gap = 520.0;
    final medallions = math.max(1, (h / gap).round());
    for (var i = 0; i < medallions; i++) {
      final y = h * (i + 0.5) / medallions;
      for (final x in [mid, w - mid]) {
        _sideMedallion(canvas, Offset(x, y), t * 0.78, p);
      }
    }

    // A flower in each corner, on a small plaque of its own.
    for (final c in [
      Offset(mid, mid),
      Offset(w - mid, mid),
      Offset(mid, h - mid),
      Offset(w - mid, h - mid),
    ]) {
      final scallop = _scallopPath(c, t * 0.98, 12, depth: 0.05);
      canvas
        ..drawPath(scallop, Paint()..color = p.plaque)
        ..drawPath(scallop, _line(p.line, 1.1))
        ..drawCircle(c, t * 0.82, _line(p.gold, 0.7));
      _rosette(canvas, c, t * 0.7, p);
    }
  }

  void _sideMedallion(Canvas canvas, Offset c, double r, OrnamentPalette p) {
    final scallop = _scallopPath(c, r, 12, depth: 0.05);
    canvas
      ..drawPath(scallop, Paint()..color = p.plaque)
      ..drawPath(scallop, _line(p.line, 1))
      ..drawCircle(c, r * 0.72, _line(p.gold, 0.7));
    _khatam(canvas, c, r * 0.62, _line(p.line, 0.8));
    canvas.drawCircle(c, r * 0.22, Paint()..color = p.petalB);
  }

  @override
  bool shouldRepaint(covariant MushafFramePainter old) =>
      old.palette != palette || old.thickness != thickness;
}

/// Draws [child] inside the illuminated border. The child is inset by the
/// border plus a breath of paper, so nothing ever sits on the ornament.
class MushafFrame extends StatelessWidget {
  const MushafFrame({
    super.key,
    required this.palette,
    required this.child,
    this.thickness = 16,
    this.breathing = 12,
  });

  final OrnamentPalette palette;
  final Widget child;
  final double thickness;
  final double breathing;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: MushafFramePainter(palette: palette, thickness: thickness),
      child: Padding(
        padding: EdgeInsets.all(thickness + breathing),
        child: child,
      ),
    );
  }
}

// ----------------------------------------------------------------- verse

/// The medallion that closes a verse: a scalloped rosette with the verse
/// number in its heart, in the Mushaf's own lettering.
class VerseMedallionPainter extends CustomPainter {
  const VerseMedallionPainter({required this.palette, this.active = false});

  final OrnamentPalette palette;

  /// The verse being recited or selected: the wash behind the number deepens.
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final p = palette;
    final c = size.center(Offset.zero);
    final r = math.min(size.width, size.height) / 2 - 0.5;
    final scallop = _scallopPath(c, r * 0.9, 14, depth: 0.05);
    canvas
      ..drawPath(
        scallop,
        Paint()..color = active ? p.petalA.withValues(alpha: 0.35) : p.band,
      )
      ..drawPath(scallop, _line(p.line, 1))
      ..drawCircle(c, r * 0.68, Paint()..color = p.plaque)
      ..drawCircle(c, r * 0.68, _line(p.gold, 0.9));
    // Eight small petals round the ring, in the two flower colours.
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 - math.pi / 2;
      final at = c + Offset(math.cos(a), math.sin(a)) * r * 0.9;
      canvas.drawCircle(
        at,
        r * 0.075,
        Paint()..color = i.isEven ? p.petalA : p.petalB,
      );
    }
  }

  @override
  bool shouldRepaint(covariant VerseMedallionPainter old) =>
      old.palette != palette || old.active != active;
}

/// A verse-end medallion with its number.
class VerseMedallion extends StatelessWidget {
  const VerseMedallion({
    super.key,
    required this.palette,
    required this.number,
    required this.size,
    required this.numberStyle,
    this.active = false,
  });

  final OrnamentPalette palette;

  /// Already in the Mushaf's digits.
  final String number;
  final double size;
  final TextStyle numberStyle;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: VerseMedallionPainter(palette: palette, active: active),
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(size * 0.2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                number,
                maxLines: 1,
                textDirection: TextDirection.rtl,
                style: numberStyle.copyWith(height: 1.0),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- swatch

/// A miniature of the page's border and a rosette, for the swatch.
class _SwatchPainter extends CustomPainter {
  const _SwatchPainter(this.palette);

  final OrnamentPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final p = palette;
    const t = 5.0;
    final outer = RRect.fromLTRBR(
      0.75,
      0.75,
      size.width - 0.75,
      size.height - 0.75,
      const Radius.circular(7),
    );
    final inner = outer.deflate(t);
    final band =
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRRect(outer)
          ..addRRect(inner);
    canvas
      ..drawPath(
        band,
        Paint()..color = p.band.withValues(alpha: math.min(1, p.band.a * 2.2)),
      )
      ..drawRRect(outer, _line(p.line, 1.1))
      ..drawRRect(inner, _line(p.line, 0.8))
      ..drawRRect(outer.deflate(1.8), _line(p.gold, 0.5));
    for (final c in [
      Offset(t / 2 + 0.75, t / 2 + 0.75),
      Offset(size.width - t / 2 - 0.75, t / 2 + 0.75),
      Offset(t / 2 + 0.75, size.height - t / 2 - 0.75),
      Offset(size.width - t / 2 - 0.75, size.height - t / 2 - 0.75),
    ]) {
      canvas.drawCircle(c, 1.9, Paint()..color = p.petalA);
    }
    final c = Offset(size.width / 2, t + 13);
    final scallop = _scallopPath(c, 10.5, 12, depth: 0.05);
    canvas
      ..drawPath(scallop, Paint()..color = p.plaque)
      ..drawPath(scallop, _line(p.line, 0.9));
    _rosette(canvas, c, 7, p, outline: false);
  }

  @override
  bool shouldRepaint(covariant _SwatchPainter old) => old.palette != palette;
}

/// A small page for the settings sheet: the theme's own border and rosette in
/// its ornament colours, and lines of text standing in for the page.
class ReaderThemeSwatch extends StatelessWidget {
  const ReaderThemeSwatch({super.key, required this.palette});

  final ReaderPalette palette;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 66,
      width: double.infinity,
      child: CustomPaint(
        painter: _SwatchPainter(palette.ornament),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(11, 32, 11, 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: FractionallySizedBox(
                    widthFactor: i == 2 ? 0.6 : 1,
                    child: Container(
                      height: 2.5,
                      decoration: BoxDecoration(
                        color: palette.text.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
