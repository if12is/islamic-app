import 'dart:math' as math;

import 'package:flutter/material.dart';

/// An eight-point star drawn as a fine line — two squares, one turned an eighth
/// of a turn — inside a circle, with a second, smaller star within.
///
/// The line version of the app's star motif: it can be drawn very large and
/// faint behind a card or a hero without becoming a filled shape, and it turns
/// smoothly because it is symmetric under a quarter turn.
class StarOutline extends StatelessWidget {
  const StarOutline({
    super.key,
    required this.color,
    this.strokeWidth = 1.2,
    this.size,
  });

  final Color color;
  final double strokeWidth;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final painter = CustomPaint(
      painter: StarOutlinePainter(color: color, strokeWidth: strokeWidth),
    );
    return size == null
        ? painter
        : SizedBox.square(dimension: size, child: painter);
  }
}

class StarOutlinePainter extends CustomPainter {
  const StarOutlinePainter({required this.color, this.strokeWidth = 1.2});

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2 - strokeWidth;
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeJoin = StrokeJoin.round;

    Path square(double r, double turn) {
      final path = Path();
      for (var i = 0; i < 4; i++) {
        final angle = turn + i * math.pi / 2;
        final point = Offset(
          centre.dx + r * math.cos(angle),
          centre.dy + r * math.sin(angle),
        );
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      return path..close();
    }

    // The outer star and its ring.
    canvas
      ..drawPath(square(radius, math.pi / 4), paint)
      ..drawPath(square(radius, 0), paint)
      ..drawCircle(centre, radius * 0.72, paint);

    // The inner star, half the size.
    final inner = radius * 0.5;
    canvas
      ..drawPath(square(inner, math.pi / 4), paint)
      ..drawPath(square(inner, 0), paint);
  }

  @override
  bool shouldRepaint(covariant StarOutlinePainter old) =>
      old.color != color || old.strokeWidth != strokeWidth;
}
