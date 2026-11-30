import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/widgets/islamic_ornaments.dart';
import '../providers/reader_settings_provider.dart';

/// Original vector art in the spirit of the printed Madinah Mushaf: the title
/// each surah opens with, in four shapes.
///
/// Nothing here is traced or scanned. It is generated geometry — eight-pointed
/// stars, scalloped rings, petals, a woven strip — drawn from one small set of
/// helpers, so it is sharp at any size, costs no asset, and takes every colour
/// from the reader's [OrnamentPalette]: change the page colour and the title
/// changes with it.
///
/// Only the title is ornamented. The reading surface — the margins, the verse
/// markers, the text — is exactly as plain as it always was.

// ---------------------------------------------------------------- geometry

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

// ------------------------------------------------------------------ shapes

/// The Mushaf-style shapes a surah title can take. Each is a distinct piece
/// of generated vector art, drawn in the page's [OrnamentPalette].
enum MushafTitleShape {
  /// A pointed-arch cartouche between ruled wings and small rosettes.
  arch,

  /// A rectangular plaque with a lobed medallion at each end.
  plaque,

  /// A round-ended banner with a khatam star at each end.
  khatam,

  /// A quiet bar: ruled wings, a rosette at each end, nothing else.
  bar;

  /// The shape each page uses when the title style is automatic, so that
  /// changing the page colour changes the title's shape with its colours.
  static MushafTitleShape autoFor(ReaderTheme theme) => switch (theme) {
    ReaderTheme.auto => MushafTitleShape.plaque,
    ReaderTheme.light => MushafTitleShape.arch,
    ReaderTheme.sepia => MushafTitleShape.bar,
    ReaderTheme.dark => MushafTitleShape.khatam,
    ReaderTheme.green => MushafTitleShape.arch,
    ReaderTheme.mushafGreen => MushafTitleShape.plaque,
    ReaderTheme.mushafBlue => MushafTitleShape.khatam,
  };

  /// The shape to draw for a chosen [style] on [theme]; null for the plain
  /// title, which the reader draws itself.
  static MushafTitleShape? resolve(ReaderTitleStyle style, ReaderTheme theme) =>
      switch (style) {
        ReaderTitleStyle.auto => autoFor(theme),
        ReaderTitleStyle.arch => MushafTitleShape.arch,
        ReaderTitleStyle.plaque => MushafTitleShape.plaque,
        ReaderTitleStyle.khatam => MushafTitleShape.khatam,
        ReaderTitleStyle.bar => MushafTitleShape.bar,
        ReaderTitleStyle.plain => null,
      };
}

/// Draws one [shape] of surah title across the whole [Size] it is given, and
/// says where the name goes.
///
/// Everything is proportional to the height, so a taller title (larger text)
/// is the same drawing larger.
class MushafTitlePainter extends CustomPainter {
  const MushafTitlePainter({required this.shape, required this.palette});

  final MushafTitleShape shape;
  final OrnamentPalette palette;

  /// Where the name and the verse count sit, for a title of [size]. It is
  /// always a flat field in the plaque colour, so the text reads at AAA.
  static Rect contentRect(MushafTitleShape shape, Size size) {
    final w = size.width;
    final h = size.height;
    switch (shape) {
      case MushafTitleShape.arch:
        final aw = math.min(w * 0.6, h * 3.6);
        return Rect.fromLTRB(
          (w - aw) / 2 + aw * 0.12,
          h * 0.3,
          (w + aw) / 2 - aw * 0.12,
          h - 5,
        );
      case MushafTitleShape.plaque:
        final endR = h * 0.46;
        final span = w - endR * 1.8;
        final pw = span * 0.54;
        return Rect.fromCenter(
          center: Offset(w / 2, h / 2),
          width: pw - h * 0.3,
          height: h * 0.64,
        );
      case MushafTitleShape.khatam:
        final pad = h * 0.98;
        return Rect.fromLTRB(pad, h * 0.17, w - pad, h * 0.83);
      case MushafTitleShape.bar:
        final cw = math.min(w * 0.46, h * 3.1);
        return Rect.fromCenter(
          center: Offset(w / 2, h / 2),
          width: cw,
          height: h * 0.8,
        );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < size.height * 2.2) {
      return;
    }
    switch (shape) {
      case MushafTitleShape.arch:
        _arch(canvas, size);
      case MushafTitleShape.plaque:
        _plaque(canvas, size);
      case MushafTitleShape.khatam:
        _khatamBanner(canvas, size);
      case MushafTitleShape.bar:
        _bar(canvas, size);
    }
  }

  // -- arch ---------------------------------------------------------------

  void _arch(Canvas canvas, Size size) {
    final p = palette;
    final w = size.width;
    final h = size.height;
    final cy = h * 0.62;
    final aw = math.min(w * 0.6, h * 3.6);
    final frame = Rect.fromLTWH((w - aw) / 2, 2, aw, h - 4);

    // The wings: a double rule out to each edge, with a flower and a dot.
    const wingGap = 4.0;
    for (final side in const [-1.0, 1.0]) {
      final inner = w / 2 + side * (aw / 2 - 2);
      final outer = w / 2 + side * (w / 2 - 3);
      for (final dy in const [-wingGap, wingGap]) {
        canvas.drawLine(
          Offset(inner, cy + dy),
          Offset(outer, cy + dy),
          _line(dy < 0 ? p.line : p.gold, dy < 0 ? 1 : 0.7),
        );
      }
      final flower = Offset(w / 2 + side * (aw / 2 + (w - aw) / 4), cy);
      if ((w - aw) / 4 > h * 0.22) {
        _rosette(canvas, flower, h * 0.17, p, outline: false);
      }
      canvas.drawCircle(Offset(outer, cy), 2, Paint()..color = p.gold);
    }

    // The arch, double-lined, with a scalloped sill.
    final arch = IslamicOrnaments.archPath(frame, pointPixels: h * 0.46);
    canvas
      ..drawPath(arch, Paint()..color = p.band)
      ..drawPath(arch, _line(p.line, 1.5));
    final inner = IslamicOrnaments.archPath(
      frame.deflate(4),
      pointPixels: h * 0.4,
    );
    canvas
      ..drawPath(inner, Paint()..color = p.plaque)
      ..drawPath(inner, _line(p.gold, 0.9));
    // A small rosette in the spandrels either side of the point, and a star at
    // the crown.
    _khatam(canvas, Offset(w / 2, h * 0.17), h * 0.075, _line(p.line, 0.8));
    canvas.drawCircle(
      Offset(w / 2, h * 0.17),
      h * 0.028,
      Paint()..color = p.petalA,
    );
  }

  // -- plaque -------------------------------------------------------------

  void _plaque(Canvas canvas, Size size) {
    final p = palette;
    final w = size.width;
    final h = size.height;
    final cy = h / 2;
    final endR = h * 0.46;

    final barTop = h * 0.16;
    final barBottom = h * 0.84;
    final bar = RRect.fromLTRBR(
      endR * 0.9,
      barTop,
      w - endR * 0.9,
      barBottom,
      Radius.circular(h * 0.06),
    );
    canvas
      ..drawRRect(bar, Paint()..color = p.band)
      ..drawRRect(bar, _line(p.line, 1.3))
      ..drawRRect(bar.deflate(2.4), _line(p.gold, 0.7));

    final inner = bar.deflate(3.5);
    final span = bar.width;
    final plaqueW = span * 0.54;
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
      ..drawPath(plaque, _line(p.gold, 1));

    // Woven edges and a star in each field beside the plaque.
    final weave1 = _line(p.line.withValues(alpha: 0.75), 0.8);
    final weave2 = _line(p.gold.withValues(alpha: 0.95), 0.8);
    for (final side in const [-1.0, 1.0]) {
      final fieldInner = w / 2 + side * (plaqueW / 2 + 3);
      // Out to the edge of the medallion, no further, so the field is clear.
      final fieldOuter = w / 2 + side * (w / 2 - endR * 1.9);
      final left = math.min(fieldInner, fieldOuter);
      final right = math.max(fieldInner, fieldOuter);
      if (right - left <= 12) {
        continue;
      }
      _weave(
        canvas,
        Rect.fromLTRB(left, inner.top, right, inner.top + 5),
        weave1,
        weave2,
        period: 12,
      );
      _weave(
        canvas,
        Rect.fromLTRB(left, inner.bottom - 5, right, inner.bottom),
        weave1,
        weave2,
        period: 12,
      );
      final c = Offset((left + right) / 2, cy);
      final unit = math.min((right - left) / 2.6, inner.height * 0.32);
      _khatam(canvas, c, unit * 0.9, _line(p.line, 0.8));
      _rosette(canvas, c, unit * 0.55, p, outline: false);
    }

    for (final x in [endR, w - endR]) {
      final c = Offset(x, cy);
      final scallop = _scallopPath(c, endR * 0.92, 16, depth: 0.045);
      canvas
        ..drawPath(scallop, Paint()..color = p.band)
        ..drawPath(scallop, _line(p.line, 1.3))
        ..drawCircle(c, endR * 0.7, Paint()..color = p.plaque)
        ..drawCircle(c, endR * 0.7, _line(p.gold, 0.9));
      _khatam(canvas, c, endR * 0.6, _line(p.line, 0.8));
      _rosette(canvas, c, endR * 0.36, p);
    }
  }

  // -- khatam -------------------------------------------------------------

  void _khatamBanner(Canvas canvas, Size size) {
    final p = palette;
    final w = size.width;
    final h = size.height;
    final cy = h / 2;

    final pill = RRect.fromLTRBR(
      2,
      h * 0.14,
      w - 2,
      h * 0.86,
      Radius.circular(h),
    );
    canvas
      ..drawRRect(pill, Paint()..color = p.band)
      ..drawRRect(pill, _line(p.line, 1.3))
      ..drawRRect(pill.deflate(2.6), _line(p.gold, 0.7));

    // The name sits on a flat inner pill.
    final field = contentRect(MushafTitleShape.khatam, size);
    final inner = RRect.fromRectAndRadius(field.inflate(2), Radius.circular(h));
    canvas
      ..drawRRect(inner, Paint()..color = p.plaque)
      ..drawRRect(inner, _line(p.gold, 0.8));

    // A khatam star in a ring at each end, with a flower between star and name.
    for (final side in const [-1.0, 1.0]) {
      final c = Offset(w / 2 + side * (w / 2 - h * 0.5), cy);
      canvas
        ..drawCircle(c, h * 0.36, Paint()..color = p.plaque)
        ..drawCircle(c, h * 0.36, _line(p.line, 1))
        ..drawCircle(c, h * 0.3, _line(p.gold, 0.6));
      _khatam(canvas, c, h * 0.27, _line(p.line, 0.9));
      _rosette(canvas, c, h * 0.15, p, outline: false);
    }
    // Pairs of dots either side of the inner pill.
    for (final side in const [-1.0, 1.0]) {
      final x = w / 2 + side * (field.width / 2 + h * 0.3);
      for (final dy in const [-0.1, 0.1]) {
        canvas.drawCircle(
          Offset(x, cy + dy * h),
          1.6,
          Paint()..color = dy < 0 ? p.petalA : p.petalB,
        );
      }
    }
  }

  // -- bar ----------------------------------------------------------------

  void _bar(Canvas canvas, Size size) {
    final p = palette;
    final w = size.width;
    final h = size.height;
    final cy = h / 2;
    final field = contentRect(MushafTitleShape.bar, size);

    // Ruled wings from the end rosettes in towards the name.
    for (final side in const [-1.0, 1.0]) {
      final start = w / 2 + side * (w / 2 - h * 0.62);
      final end = w / 2 + side * (field.width / 2 - 2);
      for (final dy in const [-2.5, 2.5]) {
        canvas.drawLine(
          Offset(start, cy + dy),
          Offset(end, cy + dy),
          _line(dy < 0 ? p.line : p.gold, dy < 0 ? 1.1 : 0.7),
        );
      }
      // Diamonds along the rules.
      final step = (end - start) / 4;
      for (var i = 1; i < 4; i++) {
        final c = Offset(start + step * i, cy);
        final d = i.isOdd ? 2.2 : 1.6;
        canvas.drawPath(
          Path()
            ..moveTo(c.dx, c.dy - d)
            ..lineTo(c.dx + d, c.dy)
            ..lineTo(c.dx, c.dy + d)
            ..lineTo(c.dx - d, c.dy)
            ..close(),
          Paint()..color = i.isOdd ? p.petalA : p.gold,
        );
      }
      _rosette(
        canvas,
        Offset(w / 2 + side * (w / 2 - h * 0.3), cy),
        h * 0.26,
        p,
      );
    }

    // The name's own ground: a long hexagon in the plaque colour.
    final point = field.height * 0.3;
    final hex =
        Path()
          ..moveTo(field.left - point, field.center.dy)
          ..lineTo(field.left, field.top)
          ..lineTo(field.right, field.top)
          ..lineTo(field.right + point, field.center.dy)
          ..lineTo(field.right, field.bottom)
          ..lineTo(field.left, field.bottom)
          ..close();
    canvas
      ..drawPath(hex, Paint()..color = p.plaque)
      ..drawPath(hex, _line(p.line, 1));
  }

  @override
  bool shouldRepaint(covariant MushafTitlePainter old) =>
      old.shape != shape || old.palette != palette;
}

// ------------------------------------------------------------------ widget

/// A surah's title: the shape in the page's colours, with the name (and the
/// count of verses) centred on it.
///
/// Compact — about 70 px at normal text size — and it grows with the reader's
/// text scale rather than letting the name overflow.
class SurahTitle extends StatelessWidget {
  const SurahTitle({
    super.key,
    required this.shape,
    required this.palette,
    required this.name,
    required this.subtitle,
    required this.nameStyle,
    required this.subtitleStyle,
    this.baseHeight = 70,
  });

  final MushafTitleShape shape;
  final OrnamentPalette palette;
  final String name;
  final String subtitle;
  final TextStyle nameStyle;
  final TextStyle subtitleStyle;
  final double baseHeight;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.4);
    final height = baseHeight * scale;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, height);
          final field = MushafTitlePainter.contentRect(shape, size);
          return CustomPaint(
            painter: MushafTitlePainter(shape: shape, palette: palette),
            child: Stack(
              children: [
                Positioned.fromRect(
                  rect: field,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            textAlign: TextAlign.center,
                            style: nameStyle.copyWith(
                              fontSize: (nameStyle.fontSize ?? 21) * scale,
                            ),
                          ),
                          Text(
                            subtitle,
                            maxLines: 1,
                            textAlign: TextAlign.center,
                            style: subtitleStyle.copyWith(
                              fontSize: (subtitleStyle.fontSize ?? 11) * scale,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ----------------------------------------------------------------- swatch

/// The unadorned arch, as a miniature for the "plain" title style.
class _PlainArchPainter extends CustomPainter {
  const _PlainArchPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = Rect.fromLTWH(
      size.width * 0.16,
      1,
      size.width * 0.68,
      size.height - 2,
    );
    final arch = IslamicOrnaments.archPath(
      frame,
      pointPixels: size.height * 0.34,
    );
    canvas
      ..drawPath(arch, Paint()..color = color.withValues(alpha: 0.08))
      ..drawPath(arch, _line(color.withValues(alpha: 0.6), 1));
    final rule = _line(color.withValues(alpha: 0.4), 0.8);
    canvas
      ..drawLine(
        Offset(0, size.height / 2),
        Offset(frame.left - 4, size.height / 2),
        rule,
      )
      ..drawLine(
        Offset(frame.right + 4, size.height / 2),
        Offset(size.width, size.height / 2),
        rule,
      );
  }

  @override
  bool shouldRepaint(covariant _PlainArchPainter old) => old.color != color;
}

/// A miniature title for the settings sheet: [shape] in [palette], or the
/// plain arch when [shape] is null.
class TitleStyleSwatch extends StatelessWidget {
  const TitleStyleSwatch({
    super.key,
    required this.palette,
    required this.shape,
    this.height = 30,
  });

  final ReaderPalette palette;
  final MushafTitleShape? shape;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter:
            shape == null
                ? _PlainArchPainter(palette.accent)
                : MushafTitlePainter(shape: shape!, palette: palette.ornament),
      ),
    );
  }
}

/// A small page for the settings sheet: the theme's ground, its own title shape
/// in its own colours, and lines of text standing in for the page.
class ReaderThemeSwatch extends StatelessWidget {
  const ReaderThemeSwatch({
    super.key,
    required this.palette,
    required this.theme,
  });

  final ReaderPalette palette;
  final ReaderTheme theme;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TitleStyleSwatch(
          palette: palette,
          shape: MushafTitleShape.autoFor(theme),
          height: 18,
        ),
        const SizedBox(height: 6),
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
    );
  }
}
