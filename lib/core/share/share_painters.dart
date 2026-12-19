import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../widgets/islamic_ornaments.dart';
import 'share_background.dart';
import 'share_palette.dart';
import 'share_style.dart';

/// An eight-pointed star ({8/2}): two squares, one turned 45°.
Path eightPointStar(Offset centre, double radius) {
  final path = Path();
  for (final turn in [45.0, 0.0]) {
    for (var i = 0; i < 4; i++) {
      final a = (turn + i * 90) * math.pi / 180;
      final p = centre + Offset(math.cos(a), math.sin(a)) * radius;
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
  }
  return path;
}

/// Repeats one of the [SharePattern] motifs over the whole canvas, stroke
/// only, in [stroke] at [opacity]. The motifs and their numbers are the
/// approved design's; each tile is clipped to its own cell so the pieces that
/// cross a cell edge meet their neighbour's instead of doubling up.
class SharePatternPainter extends CustomPainter {
  const SharePatternPainter({
    required this.pattern,
    required this.stroke,
    required this.opacity,
  });

  final SharePattern pattern;
  final Color stroke;
  final double opacity;

  static const double _lineWidth = 2.2;

  /// Width and height of one tile of [pattern].
  static Size tileSize(SharePattern pattern) {
    final s = pattern.tile.toDouble();
    return pattern == SharePattern.arches ? Size(s, s * 1.2) : Size(s, s);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (!pattern.repeats) {
      return;
    }
    final tile = tileSize(pattern);
    final columns = (size.width / tile.width).ceil();
    final rows = (size.height / tile.height).ceil();
    final line =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _lineWidth
          ..strokeJoin = StrokeJoin.round
          ..color = stroke.withValues(alpha: opacity);

    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        canvas
          ..save()
          ..translate(column * tile.width, row * tile.height)
          ..clipRect(Offset.zero & tile);
        _tile(canvas, tile, line);
        canvas.restore();
      }
    }
  }

  void _tile(Canvas canvas, Size tile, Paint line) {
    final s = tile.width;
    switch (pattern) {
      case SharePattern.khatim:
        final c = Offset(s / 2, s / 2);
        canvas
          ..drawPath(eightPointStar(c, 44), line)
          ..drawCircle(c, 20, line);
        for (final corner in [
          Offset.zero,
          Offset(s, 0),
          Offset(0, s),
          Offset(s, s),
        ]) {
          canvas.drawPath(eightPointStar(corner, 18), line);
        }
      case SharePattern.arches:
        final w = tile.width;
        final h = tile.height;
        for (final origin in [
          Offset.zero,
          Offset(-w / 2, h * 0.5),
          Offset(w / 2, h * 0.5),
        ]) {
          canvas.drawPath(
            Path()
              ..moveTo(origin.dx + 8, origin.dy + h)
              ..lineTo(origin.dx + 8, origin.dy + h * 0.5)
              ..quadraticBezierTo(
                origin.dx + 8,
                origin.dy + h * 0.2,
                origin.dx + w / 2,
                origin.dy + 6,
              )
              ..quadraticBezierTo(
                origin.dx + w - 8,
                origin.dy + h * 0.2,
                origin.dx + w - 8,
                origin.dy + h * 0.5,
              )
              ..lineTo(origin.dx + w - 8, origin.dy + h),
            line,
          );
        }
        canvas.drawCircle(Offset(w / 2, h * 0.5 + h * 0.18), 7, line);
      case SharePattern.rosette:
        final r = s / 2;
        for (final c in [
          Offset.zero,
          Offset(s, 0),
          Offset(0, s),
          Offset(s, s),
          Offset(r, r),
        ]) {
          canvas.drawCircle(c, r, line);
        }
        canvas.drawCircle(Offset(r, r), 4, line);
      case SharePattern.lattice:
        final h = s / 2;
        canvas
          ..drawPath(
            Path()
              ..moveTo(0, h)
              ..lineTo(h, 0)
              ..lineTo(s, h)
              ..lineTo(h, s)
              ..close(),
            line,
          )
          ..drawPath(
            Path()
              ..moveTo(h, s * 0.2)
              ..lineTo(s * 0.8, h)
              ..lineTo(h, s * 0.8)
              ..lineTo(s * 0.2, h)
              ..close(),
            line,
          )
          ..drawPath(eightPointStar(Offset(h, h), 11), line);
        for (final c in [
          Offset.zero,
          Offset(s, 0),
          Offset(0, s),
          Offset(s, s),
        ]) {
          canvas.drawCircle(c, 6, line);
        }
      case SharePattern.stars:
        // The same scatter on every tile and every export: a pattern that
        // changed between frames would strobe in a video.
        var seed = 7;
        double next() {
          seed = (seed * 16807) % 2147483647;
          return seed / 2147483647;
        }

        final fill =
            Paint()
              ..style = PaintingStyle.fill
              ..color = stroke.withValues(alpha: opacity * 2.2);
        final dot = Paint()..color = stroke.withValues(alpha: opacity * 2.4);
        for (var i = 0; i < 26; i++) {
          final x = next() * s;
          final y = next() * s;
          final r = 3 + next() * 9;
          if (r > 8) {
            canvas.drawPath(eightPointStar(Offset(x, y), r), fill);
          } else {
            canvas.drawCircle(Offset(x, y), r / 4, dot);
          }
        }
      case SharePattern.classic:
        break;
    }
  }

  @override
  bool shouldRepaint(SharePatternPainter old) =>
      old.pattern != pattern || old.stroke != stroke || old.opacity != opacity;
}

/// The darkening (or lightening) laid over a photograph so type stays legible.
///
/// [alpha] is the full strength the legibility maths asked for; each layout
/// spends it differently: the centred layouts hold it evenly behind the text,
/// the bottom layout leaves the sky clear and builds up towards the foot, the
/// framed layout needs little because the panel does the work.
class ShareScrimPainter extends CustomPainter {
  const ShareScrimPainter({
    required this.layout,
    required this.colour,
    required this.alpha,
  });

  final ShareLayout layout;
  final Color colour;
  final double alpha;

  @override
  void paint(Canvas canvas, Size size) {
    if (alpha <= 0) {
      return;
    }
    final rect = Offset.zero & size;
    Color at(double a) => colour.withValues(alpha: a.clamp(0.0, 1.0));
    final paint = Paint();
    switch (layout) {
      case ShareLayout.bottom:
        paint.shader = ui.Gradient.linear(
          rect.topCenter,
          rect.bottomCenter,
          [
            at(alpha * 0.22),
            at(0),
            at(alpha * 0.55),
            at(math.min(0.92, alpha * 1.18)),
          ],
          const [0, 0.28, 0.52, 1],
        );
      case ShareLayout.framed:
        paint.color = at(alpha * 0.18);
      case ShareLayout.centred:
      case ShareLayout.minimal:
        // An ellipse 120% x 90% of the card, centred 45% down.
        final centre = Offset(size.width * 0.5, size.height * 0.45);
        final matrix =
            Matrix4.identity()
              ..translateByDouble(centre.dx, centre.dy, 0, 1)
              ..scaleByDouble(size.width * 1.2, size.height * 0.9, 1, 1);
        paint.shader = ui.Gradient.radial(
          Offset.zero,
          1,
          [at(alpha * 0.82), at(math.min(0.9, alpha * 1.08))],
          const [0, 1],
          TileMode.clamp,
          matrix.storage,
        );
    }
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(ShareScrimPainter old) =>
      old.layout != layout || old.colour != colour || old.alpha != alpha;
}

/// The imsakiya's old look: a pointed arch with a lattice inside it and
/// lanterns hanging from the top corners, on warm paper.
class ShareClassicPainter extends CustomPainter {
  const ShareClassicPainter();

  /// Height of the pointed head, in pixels rather than a fraction, so a
  /// 30-row poster keeps the same silhouette as a 29-row one.
  static const double archHead = 300;

  /// Where content may start and stop inside the arch.
  static const EdgeInsets contentInset = EdgeInsets.fromLTRB(92, 210, 92, 104);

  @override
  void paint(Canvas canvas, Size size) {
    const gold = ShareClassicColors.gold;
    const soft = ShareClassicColors.goldSoft;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = ShareClassicColors.paper,
    );

    final frame = Rect.fromLTWH(28, 96, size.width - 56, size.height - 124);
    final arch = IslamicOrnaments.archPath(frame, pointPixels: archHead);
    canvas.drawPath(arch, Paint()..color = gold.withValues(alpha: 0.16));
    canvas
      ..save()
      ..clipPath(arch);
    IslamicOrnaments.lattice(
      canvas,
      frame,
      gold.withValues(alpha: 0.35),
      cell: 62,
    );
    canvas.restore();
    canvas.drawPath(
      arch,
      Paint()
        ..color = gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );

    final inner = frame.deflate(46);
    final innerArch = IslamicOrnaments.archPath(
      inner,
      pointPixels: archHead - 46,
    );
    canvas
      ..drawPath(innerArch, Paint()..color = ShareClassicColors.paper)
      ..drawPath(
        innerArch,
        Paint()
          ..color = gold.withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );

    IslamicOrnaments.lantern(
      canvas,
      top: Offset(size.width * 0.12, 0),
      width: 78,
      cordLength: 96,
      color: gold,
    );
    IslamicOrnaments.lantern(
      canvas,
      top: Offset(size.width * 0.24, 0),
      width: 58,
      cordLength: 42,
      color: soft,
    );
    IslamicOrnaments.lantern(
      canvas,
      top: Offset(size.width * 0.88, 0),
      width: 78,
      cordLength: 96,
      color: gold,
    );
    IslamicOrnaments.lantern(
      canvas,
      top: Offset(size.width * 0.76, 0),
      width: 58,
      cordLength: 42,
      color: soft,
    );
  }

  @override
  bool shouldRepaint(ShareClassicPainter old) => false;
}
